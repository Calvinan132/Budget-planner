import { type TestContext, test } from 'node:test';
import assert from 'node:assert/strict';
import type { Transaction } from 'firebase-admin/firestore';
import { env } from '../config/env';
import { auth, db } from '../config/firebase';
import { sendOtp, setUsername, signInWithUsername, verifyOtp } from '../services/accountAuthService';

type Document = { path: string };
type Stored = Record<string, unknown>;

function mockAuthStorage(t: TestContext) {
  const stored = new Map<string, Stored>();
  const snapshot = (ref: Document) => ({
    exists: stored.has(ref.path),
    data: () => stored.get(ref.path),
    get: (key: string) => stored.get(ref.path)?.[key],
  });
  t.mock.method(db, 'runTransaction', async (work: (tx: Transaction) => unknown) => {
    const writes: (() => void)[] = [];
    const tx = {
      get: (ref: Document) => Promise.resolve(snapshot(ref)),
      getAll: (...refs: Document[]) => Promise.resolve(refs.map(snapshot)),
      set: (ref: Document, value: Stored) => writes.push(() => stored.set(ref.path, value)),
      update: (ref: Document, value: Stored) =>
        writes.push(() => stored.set(ref.path, { ...stored.get(ref.path), ...value })),
    } as unknown as Transaction;
    const result = await work(tx);
    writes.forEach((write) => write());
    return result;
  });
  return stored;
}

function configureMail(t: TestContext) {
  const previous = {
    RESEND_API_KEY: env.RESEND_API_KEY,
    OTP_FROM_EMAIL: env.OTP_FROM_EMAIL,
    OTP_SIGNING_SECRET: env.OTP_SIGNING_SECRET,
  };
  Object.assign(env, {
    RESEND_API_KEY: 'mock-email-key',
    OTP_FROM_EMAIL: 'Budget Planner <sender@example.com>',
    OTP_SIGNING_SECRET: 'a-test-secret-that-is-at-least-32-characters',
  });
  t.after(() => Object.assign(env, previous));
  const codes: string[] = [];
  t.mock.method(globalThis, 'fetch', async (_url: URL | string, init: RequestInit) => {
    const body = JSON.parse(String(init.body));
    assert.deepEqual(body.to, ['user@example.com']);
    const code = body.text.match(/\b\d{6}\b/)?.[0];
    assert.ok(code);
    codes.push(code);
    return new Response(null, { status: 200 });
  });
  return codes;
}

test('OTP limits attempts and resend, expires, and binds a name only after a correct code', async (t) => {
  const stored = mockAuthStorage(t);
  const codes = configureMail(t);
  let now = 1_000_000;
  t.mock.method(Date, 'now', () => now);
  const update = t.mock.method(auth, 'updateUser', async () => ({}));
  const uid = 'account';
  const email = 'user@example.com';
  const username = 'budget_user';

  await sendOtp(uid, email);
  const firstCode = codes[0];
  const challenge = stored.get('auth_otp_challenges/account');
  assert.ok(challenge?.digest);
  assert.notEqual(challenge.digest, firstCode);

  await assert.rejects(sendOtp(uid, email), { statusCode: 429 });
  const wrongCode = firstCode === '000000' ? '111111' : '000000';
  for (let attempt = 0; attempt < 5; attempt++) {
    await assert.rejects(verifyOtp(uid, email, wrongCode, username), { statusCode: 400 });
  }
  await assert.rejects(verifyOtp(uid, email, firstCode, username), { statusCode: 400 });
  assert.equal(update.mock.callCount(), 0);
  assert.equal(stored.has('auth_usernames/budget_user'), false);

  now += 60_000;
  await sendOtp(uid, email);
  now += 10 * 60_000;
  await assert.rejects(verifyOtp(uid, email, codes[1], username), { statusCode: 400 });

  await sendOtp(uid, email);
  await verifyOtp(uid, email, codes[2], username);
  assert.deepEqual(update.mock.calls[0].arguments, [uid, { emailVerified: true }]);
  await assert.rejects(verifyOtp(uid, email, codes[2], username), { statusCode: 400 });
  assert.deepEqual(stored.get('auth_usernames/budget_user'), { uid });
  await assert.rejects(setUsername('other-account', username), { statusCode: 409 });
  await assert.rejects(setUsername(uid, 'different_name'), { statusCode: 409 });
});

test('username sign-in checks Firebase credentials before issuing a session', async (t) => {
  const previous = env.FIREBASE_WEB_API_KEY;
  env.FIREBASE_WEB_API_KEY = 'mock-firebase-key';
  t.after(() => { env.FIREBASE_WEB_API_KEY = previous; });

  t.mock.method(db, 'collection', () => ({
    doc: () => ({ get: async () => ({ get: () => 'account' }) }),
  }));
  t.mock.method(auth, 'getUser', async () => ({ uid: 'account', email: 'user@example.com' }));
  let verified = false;
  const verify = t.mock.method(auth, 'verifyIdToken', async () => ({ uid: 'account', email_verified: verified }));
  const create = t.mock.method(auth, 'createCustomToken', async () => 'session-token');
  t.mock.method(globalThis, 'fetch', async (url: URL, init: RequestInit) => {
    assert.equal(url.hostname, 'identitytoolkit.googleapis.com');
    const body = JSON.parse(String(init.body));
    assert.equal(body.email, 'user@example.com');
    return body.password === ' app password '
      ? Response.json({ idToken: 'firebase-id-token' })
      : Response.json({ error: { message: 'INVALID_LOGIN_CREDENTIALS' } }, { status: 400 });
  });

  await assert.rejects(signInWithUsername('budget_user', 'wrong password'), { statusCode: 401 });
  await assert.rejects(signInWithUsername('budget_user', ' app password '), { statusCode: 403 });
  assert.equal(create.mock.callCount(), 0);
  verified = true;
  assert.equal(await signInWithUsername('budget_user', ' app password '), 'session-token');
  assert.deepEqual(verify.mock.calls[0].arguments, ['firebase-id-token']);
  assert.deepEqual(create.mock.calls[0].arguments, ['account']);
});
