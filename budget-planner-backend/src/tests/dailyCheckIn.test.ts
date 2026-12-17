import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { Transaction } from 'firebase-admin/firestore';
import { db } from '../config/firebase';
import { inMemoryDb } from '../config/inMemoryDb';
import { checkInStatusSchema } from '../models/dailyLog.model';
import { DailyLogService } from '../services/dailyLogService';
import { PlanService } from '../services/planService';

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

test('getTodayLog skips days before startDay and populates startDay after plan creation', async (t) => {
  const uid = 'new-plan-user';
  const stored = new Map<string, Record<string, unknown>>();
  let activePlan: Record<string, unknown> | undefined;

  const makeCollection = (prefix: string): Record<string, unknown> => ({
    doc: (id: string) => {
      const fullPath = `${prefix}/${id}`;
      return {
        path: fullPath,
        get: async () => ({
          exists: stored.has(fullPath),
          data: () => stored.get(fullPath),
        }),
        set: async (data: Record<string, unknown>) => {
          stored.set(fullPath, data);
        },
        collection: (sub: string) => makeCollection(fullPath + '/' + sub),
      };
    },
  });

  t.mock.method(db, 'collection', (name: string) => makeCollection(name));
  t.mock.method(PlanService, 'getCurrentPlan', async () => {
    if (!activePlan) throw new Error('Not found');
    return activePlan as any;
  });
  t.after(() => {
    delete inMemoryDb.dailyLogs[`${uid}_2026_12_15`];
    delete inMemoryDb.dailyLogs[`${uid}_2026_12_14`];
  });

  // 1. Before plan is created, today returns empty and is NOT persisted
  const beforePlan = await DailyLogService.getTodayLog(uid, '2026-12-15');
  assert.equal(beforePlan.items.length, 0);
  assert.equal(stored.has(`users/${uid}/ledgers/0/daily_logs/2026-12-15`), false);

  // 2. Plan is created starting on day 15
  activePlan = {
    id: `${uid}_2026_12`,
    userId: uid,
    month: 12,
    year: 2026,
    startDay: 15,
    activeDays: 17,
    dailyRoutines: [{ id: 'r1', name: 'Ăn trưa', amount: 45000, category: 'food' }],
    weeklyRoutines: [],
    monthlyFixed: [],
  };

  // 3. Day before startDay (Dec 14) must NOT generate planned routines
  const beforeStartDay = await DailyLogService.getTodayLog(uid, '2026-12-14');
  assert.equal(beforeStartDay.items.length, 0);
  assert.equal(stored.has(`users/${uid}/ledgers/0/daily_logs/2026-12-14`), false);

  // 4. Start day (Dec 15) generates and persists the planned routines
  const onStartDay = await DailyLogService.getTodayLog(uid, '2026-12-15');
  assert.equal(onStartDay.items.length, 1);
  assert.equal(onStartDay.items[0]?.name, 'Ăn trưa');
  assert.equal(onStartDay.items[0]?.category, 'food');
  assert.equal(stored.has(`users/${uid}/ledgers/0/daily_logs/2026-12-15`), true);
});
