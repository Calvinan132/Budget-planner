import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { Transaction } from 'firebase-admin/firestore';
import { db } from '../config/firebase';
import { inMemoryDb } from '../config/inMemoryDb';
import { financialDataId, readFinancialDataState, resetFinancialData } from '../services/financialDataService';

test('reset resumes after a failed batch and deletes only the requested financial data', async (t) => {
  const uid = 'reset-user';
  const marker = `financial_data_resets/${uid}`;
  const documents = new Map<string, Record<string, unknown>>();
  for (let n = 0; n < 405; n++) {
    documents.set(`users/${uid}/ledgers/0/daily_logs/2026-12-${String(n).padStart(3, '0')}`, { userId: uid });
  }
  documents.set(`users/${uid}/ledgers/0/plans/2026_12`, { userId: uid });
  documents.set(`users/${uid}/ledgers/0/savings_goals/current`, { userId: uid });
  documents.set('users/other-user/ledgers/0/plans/2026_12', { userId: 'other-user' });
  documents.set(`users/${uid}`, { email: 'account@example.com' });
  documents.set(`auth_account_names/${uid}`, { username: 'budget_user' });
  inMemoryDb.plans['reset-user_cached'] = { userId: uid };
  inMemoryDb.dailyLogs['reset-user_cached'] = { userId: uid };
  inMemoryDb.goals[uid] = [];
  t.after(() => {
    delete inMemoryDb.plans['reset-user_cached'];
    delete inMemoryDb.dailyLogs['reset-user_cached'];
    delete inMemoryDb.goals[uid];
  });

  const snapshot = (path: string) => ({
    data: () => documents.get(path),
  });
  const makeCollection = (prefix: string): Record<string, unknown> => ({
    doc: (id: string) => makeDoc(`${prefix}/${id}`),
    limit: (limit: number) => ({
      get: async () => {
        const docs = [...documents]
          .filter(([key]) => key.startsWith(`${prefix}/`) && !key.slice(prefix.length + 1).includes('/'))
          .slice(0, limit)
          .map(([path]) => ({ ref: makeDoc(path) }));
        return { docs, empty: docs.length === 0 };
      },
    }),
  });
  const makeDoc = (path: string): Record<string, unknown> => ({
    path,
    get: async () => snapshot(path),
    delete: async () => { documents.delete(path); },
    collection: (sub: string) => makeCollection(`${path}/${sub}`),
  });
  t.mock.method(db, 'collection', (collection: string) => makeCollection(collection));
  t.mock.method(db, 'runTransaction', async (work: (transaction: Transaction) => unknown) => {
    return work({
      get: ({ path }: { path: string }) => Promise.resolve(snapshot(path)),
      set: ({ path }: { path: string }, data: Record<string, unknown>) => documents.set(path, data),
      update: ({ path }: { path: string }, data: Record<string, unknown>) =>
        documents.set(path, { ...documents.get(path), ...data }),
    } as unknown as Transaction);
  });
  let commits = 0;
  t.mock.method(db, 'batch', () => {
    const paths: string[] = [];
    return {
      delete: ({ path }: { path: string }) => paths.push(path),
      commit: async () => {
        commits++;
        if (commits === 2) throw new Error('Temporary storage failure');
        assert.ok(paths.length <= 400);
        for (const path of paths) documents.delete(path);
      },
    };
  });

  await assert.rejects(resetFinancialData(uid, '0'), { statusCode: 503 });
  const firstVersion = (await readFinancialDataState(uid)).version;
  assert.notEqual(firstVersion, '0');
  assert.equal(documents.get(marker)?.pending, true);

  assert.equal(await resetFinancialData(uid, '0'), firstVersion);
  assert.equal(documents.get(marker)?.pending, false);
  assert.equal([...documents.values()].some((doc) => doc.userId === uid), false);
  assert.equal(inMemoryDb.plans['reset-user_cached'], undefined);
  assert.equal(inMemoryDb.dailyLogs['reset-user_cached'], undefined);
  assert.equal(inMemoryDb.goals[uid], undefined);
  assert.equal(documents.get('users/other-user/ledgers/0/plans/2026_12')?.userId, 'other-user');
  assert.equal(documents.get(`users/${uid}`)?.email, 'account@example.com');
  assert.equal(documents.get(`auth_account_names/${uid}`)?.username, 'budget_user');

  const newPlan = { userId: financialDataId(uid, firstVersion) };
  const newPlanPath = `users/${uid}/ledgers/${firstVersion}/plans/2026_12`;
  documents.set(newPlanPath, newPlan);
  assert.equal(await resetFinancialData(uid, '0'), firstVersion);
  assert.deepEqual(documents.get(newPlanPath), newPlan);
});
