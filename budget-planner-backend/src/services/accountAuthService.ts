import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import type { Transaction } from 'firebase-admin/firestore';
import { env } from '../config/env';
import { auth, db } from '../config/firebase';
import { HTTP_STATUS } from '../constants/statusCodes';
import { AppError } from '../middlewares/errorHandler';

const CODE_LIFETIME_MS = 10 * 60_000;
const RESEND_DELAY_MS = 60_000;
const SEND_WINDOW_MS = 60 * 60_000;
const MAX_SENDS = 5;
const MAX_ATTEMPTS = 5;

interface OtpChallenge {
  digest: string;
  expiresAt: number;
  retryAt: number;
  attempts: number;
  sends: number;
  windowStart: number;
}

function unavailable() {
  return new AppError('Dịch vụ xác thực tạm thời chưa khả dụng. Vui lòng thử lại.', HTTP_STATUS.SERVICE_UNAVAILABLE);
}

function otpSecret(): string {
  if (!env.OTP_SIGNING_SECRET || env.OTP_SIGNING_SECRET.length < 32) throw unavailable();
  return env.OTP_SIGNING_SECRET;
}

function digestCode(secret: string, uid: string, email: string, code: string): string {
  return createHmac('sha256', secret).update(JSON.stringify([uid, email, code])).digest('hex');
}

function challengeDocument(uid: string) {
  return db.collection('auth_otp_challenges').doc(uid);
}

export async function getPasswordAccount(authorization?: string) {
  if (!authorization?.startsWith('Bearer ')) {
    throw new AppError('Vui lòng đăng nhập lại.', HTTP_STATUS.UNAUTHORIZED);
  }
  try {
    const { uid } = await auth.verifyIdToken(authorization.slice(7), true);
    const user = await auth.getUser(uid);
    if (!user.disabled && user.email && user.providerData.some((provider) => provider.providerId === 'password')) {
      return { uid, email: user.email, emailVerified: user.emailVerified };
    }
  } catch (error) {
    const code = (error as { code?: string }).code;
    if (!code || ![
      'auth/argument-error', 'auth/invalid-id-token', 'auth/id-token-expired',
      'auth/id-token-revoked', 'auth/user-disabled', 'auth/user-not-found',
    ].includes(code)) throw unavailable();
  }
  throw new AppError('Vui lòng đăng nhập lại bằng tài khoản email và mật khẩu.', HTTP_STATUS.UNAUTHORIZED);
}

export async function sendOtp(uid: string, email: string): Promise<void> {
  const secret = otpSecret();
  if (!env.RESEND_API_KEY || !env.OTP_FROM_EMAIL) throw unavailable();
  const code = randomInt(1_000_000).toString().padStart(6, '0');
  const digest = digestCode(secret, uid, email, code);
  const ref = challengeDocument(uid);
  await db.runTransaction(async (tx) => {
    const previous = (await tx.get(ref)).data() as OtpChallenge | undefined;
    const now = Date.now();
    const sameWindow = previous != null && now < previous.windowStart + SEND_WINDOW_MS;
    const sends = sameWindow ? previous.sends : 0;
    if (sends >= MAX_SENDS || (previous && now < previous.retryAt)) {
      throw new AppError('Bạn đã gửi mã quá nhiều lần hoặc quá gần nhau. Vui lòng thử lại sau.', HTTP_STATUS.TOO_MANY_REQUESTS);
    }
    tx.set(ref, {
      digest,
      expiresAt: now + CODE_LIFETIME_MS,
      retryAt: now + RESEND_DELAY_MS,
      attempts: 0,
      sends: sends + 1,
      windowStart: sameWindow ? previous.windowStart : now,
    } satisfies OtpChallenge);
  });

  try {
    const response = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.RESEND_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: env.OTP_FROM_EMAIL,
        to: [email],
        subject: 'Mã xác minh Budget Planner',
        text: `Mã OTP của bạn là ${code}. Mã có hiệu lực trong 10 phút. Không chia sẻ mã này với người khác.`,
      }),
      signal: AbortSignal.timeout(8_000),
    });
    if (!response.ok) {
      console.warn('[AccountAuth] Email provider returned HTTP', response.status);
      throw unavailable();
    }
  } catch {
    // An ambiguous send may still be delivered. Keep its code valid and preserve the resend limit.
    throw new AppError('Chưa xác nhận được việc gửi email. Hãy kiểm tra hộp thư hoặc thử gửi lại sau một phút.', HTTP_STATUS.SERVICE_UNAVAILABLE);
  }
}

async function claimUsername(tx: Transaction, uid: string, username: string): Promise<void> {
  const alias = db.collection('auth_usernames').doc(username);
  const account = db.collection('auth_account_names').doc(uid);
  const [aliasDoc, accountDoc] = await tx.getAll(alias, account);
  if (aliasDoc.exists && aliasDoc.get('uid') !== uid) {
    throw new AppError('Tên đăng nhập đã được sử dụng. Hãy chọn tên khác.', HTTP_STATUS.CONFLICT);
  }
  if (accountDoc.exists && accountDoc.get('username') !== username) {
    throw new AppError('Tài khoản đã có tên đăng nhập.', HTTP_STATUS.CONFLICT);
  }
  tx.set(alias, { uid });
  tx.set(account, { username });
}

export async function setUsername(uid: string, username: string): Promise<void> {
  await db.runTransaction((tx) => claimUsername(tx, uid, username));
}

export async function getUsername(uid: string): Promise<string | null> {
  const account = await db.collection('auth_account_names').doc(uid).get();
  return (account.get('username') as string | undefined) ?? null;
}

export async function verifyOtp(uid: string, email: string, code: string, username: string): Promise<void> {
  const digest = Buffer.from(digestCode(otpSecret(), uid, email, code), 'hex');
  const ref = challengeDocument(uid);
  const approvedUntil = await db.runTransaction(async (tx) => {
    const challenge = (await tx.get(ref)).data() as OtpChallenge | undefined;
    if (!challenge || challenge.expiresAt <= Date.now() || challenge.attempts >= MAX_ATTEMPTS) {
      return null;
    }
    const expected = Buffer.from(challenge.digest, 'hex');
    if (expected.length !== digest.length || !timingSafeEqual(expected, digest)) {
      // Commit the attempt even though the request will be rejected.
      tx.update(ref, { attempts: challenge.attempts + 1 });
      return null;
    }
    await claimUsername(tx, uid, username);
    return challenge.expiresAt;
  });
  if (approvedUntil == null) {
    throw new AppError('Mã không đúng, đã hết hạn hoặc đã vượt quá số lần thử. Bạn có thể yêu cầu mã mới.', HTTP_STATUS.BAD_REQUEST);
  }
  // Keep a valid challenge retryable if Firebase is temporarily unavailable.
  await auth.updateUser(uid, { emailVerified: true });
  await db.runTransaction(async (tx) => {
    const challenge = await tx.get(ref);
    if (challenge.get('expiresAt') === approvedUntil) {
      tx.update(ref, { digest: '', expiresAt: 0 });
    }
  });
}

export async function signInWithUsername(username: string, password: string): Promise<string> {
  const key = env.FIREBASE_WEB_API_KEY;
  if (!key) throw unavailable();
  const invalid = () => new AppError('Tên đăng nhập, email hoặc mật khẩu không chính xác.', HTTP_STATUS.UNAUTHORIZED);
  const alias = await db.collection('auth_usernames').doc(username).get();
  const uid: unknown = alias.get('uid');
  if (typeof uid !== 'string') throw invalid();
  const user = await auth.getUser(uid).catch((error: { code?: string }) => {
    if (error.code === 'auth/user-not-found') throw invalid();
    throw error;
  });
  if (user.disabled || !user.email) throw invalid();
  const url = new URL('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword');
  url.searchParams.set('key', key);
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: user.email, password, returnSecureToken: true }),
    signal: AbortSignal.timeout(8_000),
  });
  const data = await response.json() as { idToken?: string; error?: { message?: string } };
  if (response.status === 429 || data.error?.message?.startsWith('TOO_MANY_ATTEMPTS_TRY_LATER')) {
    throw new AppError('Quá nhiều lần thử. Vui lòng thử lại sau.', HTTP_STATUS.TOO_MANY_REQUESTS);
  }
  if (response.status === 400 && [
    'INVALID_LOGIN_CREDENTIALS', 'INVALID_PASSWORD', 'EMAIL_NOT_FOUND', 'USER_DISABLED',
  ].includes(data.error?.message ?? '')) throw invalid();
  if (!response.ok) throw unavailable();
  if (!data.idToken) throw invalid();
  const session = await auth.verifyIdToken(data.idToken);
  if (session.uid !== uid) throw invalid();
  if (!session.email_verified) {
    throw new AppError('Hãy đăng nhập bằng email để hoàn tất xác minh OTP.', HTTP_STATUS.FORBIDDEN);
  }
  return auth.createCustomToken(uid);
}
