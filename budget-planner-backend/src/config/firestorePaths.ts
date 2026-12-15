import type { CollectionReference, DocumentReference } from 'firebase-admin/firestore';
import { db } from './firebase';

const UUID_SUFFIX_REGEX = /^(.*)~([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$/;
const INITIAL_LEDGER_VERSION = '0';

export interface ParsedFinancialDataId {
  uid: string;
  version: string;
}

/**
 * Splits a financial data ID (`uid` or `uid~<uuid>`) into its owning Firebase
 * UID and active ledger version.
 */
export function parseFinancialDataId(dataId: string): ParsedFinancialDataId {
  const match = UUID_SUFFIX_REGEX.exec(dataId);
  if (match) {
    return {
      uid: match[1]!,
      version: match[2]!,
    };
  }
  return {
    uid: dataId,
    version: INITIAL_LEDGER_VERSION,
  };
}

export function userDocRef(uid: string): DocumentReference {
  return db.collection('users').doc(uid);
}

export function userLedgerRef(dataId: string): DocumentReference {
  const { uid, version } = parseFinancialDataId(dataId);
  return userDocRef(uid).collection('ledgers').doc(version);
}

export function plansCollection(dataId: string): CollectionReference {
  return userLedgerRef(dataId).collection('plans');
}

export function planDocKey(year: number, month: number): string {
  const monthStr = month.toString().padStart(2, '0');
  return `${year}_${monthStr}`;
}

export function planDocRef(dataId: string, year: number, month: number): DocumentReference {
  return plansCollection(dataId).doc(planDocKey(year, month));
}

export function dailyLogsCollection(dataId: string): CollectionReference {
  return userLedgerRef(dataId).collection('daily_logs');
}

export function dailyLogDocRef(dataId: string, dateStr: string): DocumentReference {
  return dailyLogsCollection(dataId).doc(dateStr);
}

export function savingsGoalsCollection(dataId: string): CollectionReference {
  return userLedgerRef(dataId).collection('savings_goals');
}

export function savingsGoalsDocRef(dataId: string): DocumentReference {
  return savingsGoalsCollection(dataId).doc('current');
}

export function customCategoriesDocRef(uid: string): DocumentReference {
  return userDocRef(uid).collection('custom_categories').doc('current');
}
