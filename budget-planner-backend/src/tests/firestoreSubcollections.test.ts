import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  dailyLogDocRef,
  dailyLogsCollection,
  parseFinancialDataId,
  planDocRef,
  savingsGoalsDocRef,
} from '../config/firestorePaths';
import { db } from '../config/firebase';
import { ReportService } from '../services/reportService';

test('firestorePaths builds clean subcollection paths for initial and reset versions', () => {
  const initial = parseFinancialDataId('userA');
  assert.deepEqual(initial, { uid: 'userA', version: '0' });
  assert.equal(planDocRef('userA', 2026, 12).path, 'users/userA/ledgers/0/plans/2026_12');
  assert.equal(dailyLogDocRef('userA', '2026-12-15').path, 'users/userA/ledgers/0/daily_logs/2026-12-15');
  assert.equal(savingsGoalsDocRef('userA').path, 'users/userA/ledgers/0/savings_goals/current');

  const uuid = '69de31a8-11d6-41c1-a9a8-aa38bf6f7538';
  const resetId = `userB~${uuid}`;
  assert.deepEqual(parseFinancialDataId(resetId), { uid: 'userB', version: uuid });
  assert.equal(planDocRef(resetId, 2026, 1).path, `users/userB/ledgers/${uuid}/plans/2026_01`);
  assert.equal(dailyLogsCollection(resetId).path, `users/userB/ledgers/${uuid}/daily_logs`);
});

test('ReportService queries only the target month range inside the user ledger subcollection', async (t) => {
  const uid = 'report-user';
  const queries: Array<{ path: string; filters: Array<[string, string, string]> }> = [];

  const makeCollection = (prefix: string): Record<string, unknown> => ({
    doc: (id: string) => ({
      path: `${prefix}/${id}`,
      get: async () => ({ exists: false, data: () => undefined }),
      collection: (sub: string) => makeCollection(`${prefix}/${id}/${sub}`),
    }),
    where: (field: string, op: string, value: string) => {
      const filters: Array<[string, string, string]> = [[field, op, value]];
      const queryObj = {
        where: (f2: string, op2: string, v2: string) => {
          filters.push([f2, op2, v2]);
          return queryObj;
        },
        orderBy: () => queryObj,
        get: async () => {
          queries.push({ path: prefix, filters });
          return { docs: [] };
        },
      };
      return queryObj;
    },
  });

  t.mock.method(db, 'collection', (name: string) => makeCollection(name));

  const history = await ReportService.getDailyHistory(uid, 12, 2026);
  assert.equal(history.daysCount, 0);
  assert.equal(queries.length, 1);
  assert.equal(queries[0]!.path, `users/${uid}/ledgers/0/daily_logs`);
  assert.deepEqual(queries[0]!.filters, [
    ['date', '>=', '2026-12-01'],
    ['date', '<=', '2026-12-31'],
  ]);

  const yearHistory = await ReportService.getDailyHistory(uid, 12, 2026, '2026-01-01', '2026-12-31');
  assert.equal(yearHistory.startDate, '2026-01-01');
  assert.equal(yearHistory.endDate, '2026-12-31');
  assert.deepEqual(queries[1]!.filters, [
    ['date', '>=', '2026-01-01'],
    ['date', '<=', '2026-12-31'],
  ]);
});
