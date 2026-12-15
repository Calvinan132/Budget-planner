import { randomUUID } from 'node:crypto';
import type { CollectionReference } from 'firebase-admin/firestore';
import { db } from '../config/firebase';
import {
  dailyLogsCollection,
  plansCollection,
  savingsGoalsDocRef,
  userLedgerRef,
} from '../config/firestorePaths';
import { inMemoryDb } from '../config/inMemoryDb';
import { HTTP_STATUS } from '../constants/statusCodes';
import { AppError } from '../middlewares/errorHandler';

export const initialDataVersion = '0';
export const dataVersionHeader = 'x-financial-data-version';

interface ResetState {
  version: string;
  previousVersion: string;
  pending: boolean;
}

const pendingCleanups = new Map<string, Promise<string>>();

function resetDocument(uid: string) {
  return db.collection('financial_data_resets').doc(uid);
}

export function financialDataId(uid: string, version: string): string {
  return version === initialDataVersion ? uid : `${uid}~${version}`;
}

export function financialDataOwner(id: string): string {
  // Reset versions are UUIDs. Only strip the reserved suffix from data IDs.
  return id.replace(/~[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/, '');
}

export async function readFinancialDataState(uid: string): Promise<ResetState> {
  const doc = await resetDocument(uid).get();
  return (doc.data() as ResetState | undefined) ??
    { version: initialDataVersion, previousVersion: '', pending: false };
}

async function removeCollectionDocuments(collection: CollectionReference): Promise<void> {
  const query = collection.limit(400);
  while (true) {
    const page = await query.get();
    if (page.empty) return;
    const batch = db.batch();
    for (const doc of page.docs) batch.delete(doc.ref);
    await batch.commit();
  }
}

export async function resetFinancialData(uid: string, expectedVersion: string): Promise<string> {
  const ref = resetDocument(uid);
  const reset = await db.runTransaction(async (tx) => {
    const doc = await tx.get(ref);
    const current = doc.data() as ResetState | undefined;
    if (current?.previousVersion === expectedVersion) return current;
    if (expectedVersion !== (current?.version ?? initialDataVersion)) {
      throw new AppError('Dữ liệu tài khoản đã thay đổi. Hãy mở lại ứng dụng.', HTTP_STATUS.CONFLICT);
    }
    if (current?.pending) return current;

    const next = { version: randomUUID(), previousVersion: expectedVersion, pending: true };
    tx.set(ref, next);
    return next;
  });

  if (!reset.pending) return reset.version;
  const cleanupKey = financialDataId(uid, reset.version);
  const pending = pendingCleanups.get(cleanupKey);
  if (pending) return pending;
  const cleanup = finishReset(uid, reset).finally(() => pendingCleanups.delete(cleanupKey));
  pendingCleanups.set(cleanupKey, cleanup);
  return cleanup;
}

async function finishReset(uid: string, reset: ResetState): Promise<string> {
  const ref = resetDocument(uid);
  const oldDataId = financialDataId(uid, reset.previousVersion);

  // Once the revision changes, unfinished requests can only affect the old ledger.
  try {
    await removeCollectionDocuments(plansCollection(oldDataId));
    await removeCollectionDocuments(dailyLogsCollection(oldDataId));
    await savingsGoalsDocRef(oldDataId).delete();
    await userLedgerRef(oldDataId).delete();

    for (const [key, plan] of Object.entries(inMemoryDb.plans)) {
      if (plan.userId === oldDataId) delete inMemoryDb.plans[key];
    }
    for (const [key, log] of Object.entries(inMemoryDb.dailyLogs)) {
      if (log.userId === oldDataId) delete inMemoryDb.dailyLogs[key];
    }
    delete inMemoryDb.goals[oldDataId];

    await db.runTransaction(async (tx) => {
      const current = (await tx.get(ref)).data() as ResetState | undefined;
      if (current?.version === reset.version && current.pending) {
        tx.update(ref, { pending: false });
      }
    });
  } catch (error) {
    console.error('[FinancialData] Reset incomplete:', error);
    throw new AppError('Chưa đặt lại xong dữ liệu. Vui lòng thử lại.', HTTP_STATUS.SERVICE_UNAVAILABLE);
  }

  return reset.version;
}
