import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { Transaction } from 'firebase-admin/firestore';
import { db } from '../config/firebase';
import { checkInStatusSchema } from '../models/dailyLog.model';
import { DailyLogService } from '../services/dailyLogService';

test('check-in updates actual spending for only that day, including retries and undo', async (t) => {
  const uid = 'check-in-test';
  const planPath = `users/${uid}/ledgers/0/plans/2026_12`;
  const dayPath = `users/${uid}/ledgers/0/daily_logs/2026-12-12`;
  const nextDayPath = `users/${uid}/ledgers/0/daily_logs/2026-12-13`;
  const breakfast = {
    id: 'meal',
    routineId: 'breakfast',
    name: 'Ăn sáng',
    amount: 20_000,
    type: 'daily',
    status: 'completed', // Older clients recorded only the planned amount.
  };
  const documents = new Map<string, Record<string, unknown>>([
    [planPath, { actualSpent: 20_000, savedAmount: 1_000, dailyRoutines: [{ amount: 20_000 }] }],
    [dayPath, { items: [breakfast] }],
    [nextDayPath, { items: [{ ...breakfast, id: 'meal-tomorrow', status: 'pending' }] }],
  ]);
  const transaction = t.mock.method(db, 'runTransaction', async (work: (tx: Transaction) => unknown) => {
    const writes = new Map<string, Record<string, unknown>>();
    const result = await work({
      get: async ({ path }: { path: string }) => ({
        exists: documents.has(path),
        data: () => structuredClone(documents.get(path)),
      }),
      set: ({ path }: { path: string }, value: Record<string, unknown>) => writes.set(path, value),
    } as unknown as Transaction);
    for (const [path, value] of writes) documents.set(path, value);
    return result;
  });

  const patch = (status: string, actualAmount?: number) => DailyLogService.updateCheckInStatus(
    uid,
    checkInStatusSchema.parse({ itemId: 'meal', status, actualAmount }),
    '2026-12-12',
  );
  const adjusted = await patch('completed', 22_000);
  assert.equal(adjusted.updatedItem.amount, 20_000);
  assert.equal(adjusted.updatedItem.actualAmount, 22_000);
  assert.equal(documents.get(planPath)?.actualSpent, 22_000);

  await patch('completed', 22_000);
  await patch('completed'); // A retry from an older client keeps the stored value.
  assert.equal(documents.get(planPath)?.actualSpent, 22_000);
  await patch('completed', 18_000);
  assert.equal(documents.get(planPath)?.actualSpent, 18_000);

  const skipped = await patch('skipped');
  assert.equal(skipped.updatedItem.actualAmount, undefined);
  assert.equal(documents.get(planPath)?.actualSpent, 0);
  assert.equal(documents.get(planPath)?.savedAmount, 21_000);

  await patch('completed', 22_000);
  const undone = await patch('pending');
  assert.equal(undone.updatedItem.actualAmount, undefined);
  assert.equal(documents.get(planPath)?.actualSpent, 0);
  assert.equal(documents.get(planPath)?.savedAmount, 1_000);
  assert.deepEqual(documents.get(planPath)?.dailyRoutines, [{ amount: 20_000 }]);
  assert.deepEqual(documents.get(nextDayPath)?.items, [
    { ...breakfast, id: 'meal-tomorrow', status: 'pending' },
  ]);
  await assert.rejects(
    DailyLogService.updateCheckInStatus(uid, checkInStatusSchema.parse({
      itemId: 'meal',
      status: 'completed',
      actualAmount: 24_000,
      expectedStatus: 'completed',
    }), '2026-12-12'),
    { statusCode: 409 },
  );
  assert.equal(documents.get(planPath)?.actualSpent, 0);
  assert.equal(transaction.mock.callCount(), 8);
});
