import { v4 as uuidv4 } from 'uuid';
import { DateTime } from 'luxon';
import { CheckInStatusDTO, DailyCheckInItem, DailyLog, UnexpectedExpense, UnexpectedExpenseDTO } from '../models/dailyLog.model';
import { MonthlyPlan } from '../models/plan.model';
import { AppError } from '../middlewares/errorHandler';
import { HTTP_STATUS } from '../constants/statusCodes';
import { MESSAGES } from '../constants/messages';
import { PlanService } from './planService';
import { env } from '../config/env';
import { inMemoryDb } from '../config/inMemoryDb';
import { db } from '../config/firebase';
import { dailyLogDocRef, planDocRef } from '../config/firestorePaths';

function applyCheckIn(log: DailyLog | undefined, dto: CheckInStatusDTO, day: number) {
  if (!log) {
    throw new AppError(MESSAGES.DAILY.LOG_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
  }
  const index = log.items.findIndex((item) =>
    item.id === dto.itemId || `daily_${item.routineId}_${day}` === dto.itemId
  );
  if (index === -1) {
    throw new AppError(MESSAGES.DAILY.ITEM_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
  }

  const item = log.items[index]!;
  if (dto.expectedStatus && item.status !== dto.expectedStatus) {
    throw new AppError('This expense is no longer checked in as spent', HTTP_STATUS.CONFLICT);
  }
  const { actualAmount: oldAmount, ...plannedItem } = item;
  const oldSpent = item.status === 'completed' ? (oldAmount ?? item.amount) : 0;
  const newSpent = dto.status === 'completed'
    ? (dto.actualAmount ?? (item.status === 'completed' ? oldSpent : item.amount))
    : 0;
  const actualDelta = newSpent - oldSpent;
  const savedDelta = (dto.status === 'skipped' ? item.amount : 0)
    - (item.status === 'skipped' ? item.amount : 0);

  if (item.status === dto.status && actualDelta === 0) {
    return { dailyLog: log, updatedItem: item, actualDelta, savedDelta };
  }
  const updatedItem: DailyCheckInItem = {
    ...plannedItem,
    status: dto.status,
    ...(dto.status === 'completed' ? { actualAmount: newSpent } : {}),
  };
  const items = [...log.items];
  items[index] = updatedItem;
  const dailyLog = { ...log, items, updatedAt: new Date().toISOString() };
  return { dailyLog, updatedItem, actualDelta, savedDelta };
}

function applyCheckInTotals(plan: MonthlyPlan | undefined, actualDelta: number, savedDelta: number) {
  if (!plan || (actualDelta === 0 && savedDelta === 0)) return undefined;
  return {
    ...plan,
    actualSpent: Math.max(0, Math.round((plan.actualSpent + actualDelta) * 100) / 100),
    savedAmount: Math.max(0, Math.round((plan.savedAmount + savedDelta) * 100) / 100),
    updatedAt: new Date().toISOString(),
  };
}

export class DailyLogService {
  public static getDailyLogDocId(userId: string, dateStr: string): string {
    const sanitizedDate = dateStr.replace(/-/g, '_');
    return `${userId}_${sanitizedDate}`;
  }

  private static buildItemsFromPlan(plan: MonthlyPlan): DailyCheckInItem[] {
    const items: DailyCheckInItem[] = [];
    plan.dailyRoutines.forEach((routine: any) => {
      items.push({
        id: uuidv4(),
        routineId: routine.id,
        name: routine.name,
        amount: routine.amount,
        ...(routine.category ? { category: routine.category } : {}),
        type: 'daily',
        status: 'pending',
      });
    });

    plan.weeklyRoutines.forEach((routine: any) => {
      items.push({
        id: uuidv4(),
        routineId: routine.id,
        name: routine.name,
        amount: routine.amount,
        ...(routine.category ? { category: routine.category } : {}),
        type: 'weekly',
        status: 'pending',
      });
    });
    return items;
  }

  private static isDateActiveForPlan(dt: DateTime, plan: MonthlyPlan | undefined): plan is MonthlyPlan {
    if (!plan) return false;
    const startDay = plan.startDay && plan.startDay > 0 ? plan.startDay : 1;
    return dt.day >= startDay;
  }

  private static async backfillEmptyLogIfNeeded(
    userId: string,
    dateStr: string,
    docId: string,
    dt: DateTime,
    existing: DailyLog,
  ): Promise<DailyLog> {
    if (existing.items.length > 0) return existing;

    let plan: MonthlyPlan | undefined;
    try {
      plan = await PlanService.getCurrentPlan(userId, dt.month, dt.year);
    } catch (_) {
      return existing;
    }

    if (!this.isDateActiveForPlan(dt, plan)) return existing;
    const items = this.buildItemsFromPlan(plan);
    if (items.length === 0) return existing;

    const updated: DailyLog = {
      ...existing,
      items,
      updatedAt: new Date().toISOString(),
    };
    inMemoryDb.dailyLogs[docId] = updated;
    try {
      await dailyLogDocRef(userId, dateStr).set(updated, { merge: true });
    } catch (err) {
      console.warn('[DailyLogService] Firestore backfill today log failed:', err);
    }
    return updated;
  }

  public static async getTodayLog(userId: string, targetDate?: string): Promise<DailyLog> {
    const dateStr = targetDate || DateTime.now().setZone('Asia/Ho_Chi_Minh').toISODate()!;
    const docId = this.getDailyLogDocId(userId, dateStr);
    const dt = DateTime.fromISO(dateStr);

    // ⚡ SHORT-CIRCUIT: Có trong inMemoryDb rồi thì trả về ngay (tự bổ sung nếu trước đó bị lưu rỗng)
    if (inMemoryDb.dailyLogs[docId]) {
      return this.backfillEmptyLogIfNeeded(userId, dateStr, docId, dt, inMemoryDb.dailyLogs[docId]);
    }

    // ⚡ SHORT-CIRCUIT: Với dev_user_monitor, tạo luôn daily log mẫu mà không gọi Firestore
    if (userId === 'dev_user_monitor') {
      let plan: MonthlyPlan | undefined;
      try {
        plan = await PlanService.getCurrentPlan(userId, dt.month, dt.year);
      } catch (_) {}

      const items = this.isDateActiveForPlan(dt, plan) ? this.buildItemsFromPlan(plan) : [];
      const now = new Date().toISOString();
      const newLog: DailyLog = { id: docId, userId, date: dateStr, items, unexpectedExpenses: [], createdAt: now, updatedAt: now };
      inMemoryDb.dailyLogs[docId] = newLog;
      return newLog;
    }

    // 1. Try reading from Firestore for real users
    try {
      const logDoc = await dailyLogDocRef(userId, dateStr).get();
      if (logDoc.exists) {
        const log = logDoc.data() as DailyLog;
        inMemoryDb.dailyLogs[docId] = log;
        return this.backfillEmptyLogIfNeeded(userId, dateStr, docId, dt, log);
      }
    } catch (err) {
      console.warn('[DailyLogService] Firestore getTodayLog failed, trying inMemoryDb:', err);
    }

    // 2. Not exists: generate from MonthlyPlan (only if plan exists and date >= plan.startDay)
    let plan: MonthlyPlan | undefined;
    try {
      plan = await PlanService.getCurrentPlan(userId, dt.month, dt.year);
    } catch (_) {
      // Plan might not exist yet
    }

    const now = new Date().toISOString();
    if (!this.isDateActiveForPlan(dt, plan)) {
      // Do NOT persist an empty log before a plan exists or before plan.startDay
      return {
        id: docId,
        userId,
        date: dateStr,
        items: [],
        unexpectedExpenses: [],
        createdAt: now,
        updatedAt: now,
      };
    }

    const items = this.buildItemsFromPlan(plan);
    const newLog: DailyLog = {
      id: docId,
      userId,
      date: dateStr,
      items,
      unexpectedExpenses: [],
      createdAt: now,
      updatedAt: now,
    };

    inMemoryDb.dailyLogs[docId] = newLog;
    try {
      await dailyLogDocRef(userId, dateStr).set(newLog);
    } catch (err) {
      console.warn('[DailyLogService] Firestore create today log failed, stored in inMemoryDb:', err);
    }

    return newLog;
  }

  public static async updateCheckInStatus(
    userId: string,
    dto: CheckInStatusDTO,
    targetDate?: string
  ): Promise<{ dailyLog: DailyLog; updatedItem: DailyCheckInItem }> {
    const dateStr = targetDate || DateTime.now().setZone('Asia/Ho_Chi_Minh').toISODate()!;
    const logDocId = this.getDailyLogDocId(userId, dateStr);
    const dt = DateTime.fromISO(dateStr);
    const planDocId = PlanService.getPlanDocId(userId, dt.year, dt.month);

    const logRef = dailyLogDocRef(userId, dateStr);
    const planRef = planDocRef(userId, dt.year, dt.month);

    // An offline-generated item can arrive before the server has created this day's log.
    if (dto.itemId.startsWith('daily_')) await this.getTodayLog(userId, dateStr);

    try {
      const result = await db.runTransaction(async (transaction) => {
        const logDoc = await transaction.get(logRef);
        const planDoc = await transaction.get(planRef);
        const original = logDoc.exists ? (logDoc.data() as DailyLog) : inMemoryDb.dailyLogs[logDocId];
        const next = applyCheckIn(original, dto, dt.day);
        const plan = planDoc.exists ? (planDoc.data() as MonthlyPlan) : undefined;
        const updatedPlan = applyCheckInTotals(plan, next.actualDelta, next.savedDelta);

        if (next.dailyLog !== original || !logDoc.exists) {
          transaction.set(logRef, next.dailyLog, { merge: true });
        }
        if (updatedPlan) transaction.set(planRef, updatedPlan, { merge: true });
        return { dailyLog: next.dailyLog, updatedItem: next.updatedItem, updatedPlan };
      });

      if (result.updatedPlan) inMemoryDb.plans[planDocId] = result.updatedPlan;
      inMemoryDb.dailyLogs[logDocId] = result.dailyLog;
      return { dailyLog: result.dailyLog, updatedItem: result.updatedItem };
    } catch (error) {
      if (error instanceof AppError) throw error;
      if (env.NODE_ENV === 'production') {
        console.error('[DailyLogService] Could not save check-in:', error);
        throw new AppError('Unable to save the daily check-in', HTTP_STATUS.SERVICE_UNAVAILABLE);
      }

      const next = applyCheckIn(inMemoryDb.dailyLogs[logDocId], dto, dt.day);
      const updatedPlan = applyCheckInTotals(inMemoryDb.plans[planDocId], next.actualDelta, next.savedDelta);
      if (updatedPlan) inMemoryDb.plans[planDocId] = updatedPlan;
      inMemoryDb.dailyLogs[logDocId] = next.dailyLog;
      return { dailyLog: next.dailyLog, updatedItem: next.updatedItem };
    }
  }

  public static async addUnexpectedExpense(
    userId: string,
    dto: UnexpectedExpenseDTO,
    targetDate?: string
  ): Promise<{ dailyLog: DailyLog; expense: UnexpectedExpense }> {
    const dateStr = targetDate || DateTime.now().setZone('Asia/Ho_Chi_Minh').toISODate()!;
    const logDocId = this.getDailyLogDocId(userId, dateStr);
    const dt = DateTime.fromISO(dateStr);
    const planDocId = PlanService.getPlanDocId(userId, dt.year, dt.month);

    const newExpense: UnexpectedExpense = {
      id: uuidv4(),
      amount: dto.amount,
      reason: dto.reason,
      ...(dto.category ? { category: dto.category } : {}),
      createdAt: new Date().toISOString(),
    };

    const logRef = dailyLogDocRef(userId, dateStr);
    const planRef = planDocRef(userId, dt.year, dt.month);

    try {
      return await db.runTransaction(async (transaction) => {
        // 1. ALL READS FIRST
        const logDoc = await transaction.get(logRef);
        const planDoc = await transaction.get(planRef);

        let dailyLog = logDoc.exists ? (logDoc.data() as DailyLog) : inMemoryDb.dailyLogs[logDocId];

        if (!dailyLog) {
          dailyLog = {
            id: logDocId,
            userId,
            date: dateStr,
            items: [],
            unexpectedExpenses: [],
            createdAt: new Date().toISOString(),
            updatedAt: new Date().toISOString(),
          };
        }

        dailyLog.unexpectedExpenses.push(newExpense);
        dailyLog.updatedAt = new Date().toISOString();

        // 2. ALL WRITES AFTER READS
        transaction.set(logRef, dailyLog, { merge: true });

        if (planDoc.exists) {
          const plan = planDoc.data() as MonthlyPlan;
          const updatedPlan = {
            ...plan,
            actualSpent: Math.round((plan.actualSpent + dto.amount) * 100) / 100,
            // Heo đất trừ đi khoản chi phát sinh theo công thức người dùng yêu cầu: - (Số tiền hoạt động phát sinh trong ngày)
            savedAmount: Math.round((plan.savedAmount - dto.amount) * 100) / 100,
            updatedAt: new Date().toISOString(),
          };
          transaction.set(planRef, updatedPlan, { merge: true });
          inMemoryDb.plans[planDocId] = updatedPlan;
        }

        inMemoryDb.dailyLogs[logDocId] = dailyLog;
        return { dailyLog, expense: newExpense };
      });
    } catch (err) {
      console.warn('[DailyLogService] Firestore addUnexpectedExpense failed, falling back to inMemoryDb:', err);

      let dailyLog = inMemoryDb.dailyLogs[logDocId];
      if (!dailyLog) {
        dailyLog = {
          id: logDocId,
          userId,
          date: dateStr,
          items: [],
          unexpectedExpenses: [],
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString(),
        };
        inMemoryDb.dailyLogs[logDocId] = dailyLog;
      }

      dailyLog.unexpectedExpenses.push(newExpense);
      dailyLog.updatedAt = new Date().toISOString();

      const plan = inMemoryDb.plans[planDocId] as MonthlyPlan | undefined;
      if (plan) {
        plan.actualSpent = Math.round((plan.actualSpent + dto.amount) * 100) / 100;
        plan.savedAmount = Math.round((plan.savedAmount - dto.amount) * 100) / 100;
        plan.updatedAt = new Date().toISOString();
      }

      return { dailyLog, expense: newExpense };
    }
  }

  /**
   * Update amount / reason of an existing unexpected expense (chỉ chỉnh delta actualSpent)
   */
  public static async updateUnexpectedExpense(
    userId: string,
    expenseId: string,
    dto: UnexpectedExpenseDTO,
    targetDate?: string
  ): Promise<{ dailyLog: DailyLog; updatedExpense: UnexpectedExpense }> {
    const dateStr = targetDate || DateTime.now().setZone('Asia/Ho_Chi_Minh').toISODate()!;
    const logDocId = this.getDailyLogDocId(userId, dateStr);
    const dt = DateTime.fromISO(dateStr);
    const planDocId = PlanService.getPlanDocId(userId, dt.year, dt.month);

    const logRef = dailyLogDocRef(userId, dateStr);
    const planRef = planDocRef(userId, dt.year, dt.month);

    try {
      return await db.runTransaction(async (transaction) => {
        // 1. ALL READS FIRST
        const logDoc = await transaction.get(logRef);
        const planDoc = await transaction.get(planRef);

        const dailyLog = logDoc.exists ? (logDoc.data() as DailyLog) : inMemoryDb.dailyLogs[logDocId];

        if (!dailyLog) {
          throw new AppError(MESSAGES.DAILY.LOG_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
        }

        const expIndex = dailyLog.unexpectedExpenses.findIndex((e: UnexpectedExpense) => e.id === expenseId);
        if (expIndex === -1) {
          throw new AppError('Unexpected expense not found', HTTP_STATUS.NOT_FOUND);
        }

        const oldExpense = dailyLog.unexpectedExpenses[expIndex]!;
        const delta = Math.round((dto.amount - oldExpense.amount) * 100) / 100;
        const updatedExpense: UnexpectedExpense = {
          ...oldExpense,
          amount: dto.amount,
          reason: dto.reason,
          ...(dto.category ? { category: dto.category } : {}),
        };
        dailyLog.unexpectedExpenses[expIndex] = updatedExpense;
        dailyLog.updatedAt = new Date().toISOString();

        // 2. ALL WRITES AFTER READS
        transaction.set(logRef, dailyLog, { merge: true });

        if (delta !== 0 && planDoc.exists) {
          const plan = planDoc.data() as MonthlyPlan;
          const updatedPlan = {
            ...plan,
            actualSpent: Math.max(0, Math.round((plan.actualSpent + delta) * 100) / 100),
            savedAmount: Math.round((plan.savedAmount - delta) * 100) / 100,
            updatedAt: new Date().toISOString(),
          };
          transaction.set(planRef, updatedPlan, { merge: true });
          inMemoryDb.plans[planDocId] = updatedPlan;
        }

        inMemoryDb.dailyLogs[logDocId] = dailyLog;
        return { dailyLog, updatedExpense };
      });
    } catch (err: any) {
      if (err instanceof AppError) throw err;
      console.warn('[DailyLogService] Firestore updateUnexpectedExpense failed, falling back to inMemoryDb:', err);

      const dailyLog = inMemoryDb.dailyLogs[logDocId];
      if (!dailyLog) {
        throw new AppError(MESSAGES.DAILY.LOG_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
      }

      const expIndex = dailyLog.unexpectedExpenses.findIndex((e: UnexpectedExpense) => e.id === expenseId);
      if (expIndex === -1) {
        throw new AppError('Unexpected expense not found', HTTP_STATUS.NOT_FOUND);
      }

      const oldExpense = dailyLog.unexpectedExpenses[expIndex]!;
      const delta = Math.round((dto.amount - oldExpense.amount) * 100) / 100;
      const updatedExpense: UnexpectedExpense = {
        ...oldExpense,
        amount: dto.amount,
        reason: dto.reason,
      };
      dailyLog.unexpectedExpenses[expIndex] = updatedExpense;
      dailyLog.updatedAt = new Date().toISOString();

      const plan = inMemoryDb.plans[planDocId] as MonthlyPlan | undefined;
      if (plan && delta !== 0) {
        plan.actualSpent = Math.max(0, Math.round((plan.actualSpent + delta) * 100) / 100);
        plan.savedAmount = Math.round((plan.savedAmount - delta) * 100) / 100;
        plan.updatedAt = new Date().toISOString();
      }

      return { dailyLog, updatedExpense };
    }
  }

  /**
   * Delete / Undo an unexpected expense
   */
  public static async deleteUnexpectedExpense(
    userId: string,
    expenseId: string,
    targetDate?: string
  ): Promise<{ dailyLog: DailyLog; deletedExpense: UnexpectedExpense }> {
    const dateStr = targetDate || DateTime.now().setZone('Asia/Ho_Chi_Minh').toISODate()!;
    const logDocId = this.getDailyLogDocId(userId, dateStr);
    const dt = DateTime.fromISO(dateStr);
    const planDocId = PlanService.getPlanDocId(userId, dt.year, dt.month);

    const logRef = dailyLogDocRef(userId, dateStr);
    const planRef = planDocRef(userId, dt.year, dt.month);

    try {
      return await db.runTransaction(async (transaction) => {
        // 1. ALL READS FIRST
        const logDoc = await transaction.get(logRef);
        const planDoc = await transaction.get(planRef);

        const dailyLog = logDoc.exists ? (logDoc.data() as DailyLog) : inMemoryDb.dailyLogs[logDocId];

        if (!dailyLog) {
          throw new AppError(MESSAGES.DAILY.LOG_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
        }

        const expIndex = dailyLog.unexpectedExpenses.findIndex((e: UnexpectedExpense) => e.id === expenseId);
        if (expIndex === -1) {
          throw new AppError('Unexpected expense not found', HTTP_STATUS.NOT_FOUND);
        }

        const [deletedExpense] = dailyLog.unexpectedExpenses.splice(expIndex, 1);
        dailyLog.updatedAt = new Date().toISOString();

        // 2. ALL WRITES AFTER READS
        transaction.set(logRef, dailyLog, { merge: true });

        if (planDoc.exists && deletedExpense) {
          const plan = planDoc.data() as MonthlyPlan;
          const updatedPlan = {
            ...plan,
            actualSpent: Math.max(0, Math.round((plan.actualSpent - deletedExpense.amount) * 100) / 100),
            savedAmount: Math.round((plan.savedAmount + deletedExpense.amount) * 100) / 100,
            updatedAt: new Date().toISOString(),
          };
          transaction.set(planRef, updatedPlan, { merge: true });
          inMemoryDb.plans[planDocId] = updatedPlan;
        }

        inMemoryDb.dailyLogs[logDocId] = dailyLog;
        return { dailyLog, deletedExpense: deletedExpense! };
      });
    } catch (err: any) {
      if (err instanceof AppError) throw err;
      const dailyLog = inMemoryDb.dailyLogs[logDocId];
      if (!dailyLog) {
        throw new AppError(MESSAGES.DAILY.LOG_NOT_FOUND, HTTP_STATUS.NOT_FOUND);
      }

      const expIndex = dailyLog.unexpectedExpenses.findIndex((e: any) => e.id === expenseId);
      if (expIndex === -1) {
        throw new AppError('Unexpected expense not found', HTTP_STATUS.NOT_FOUND);
      }

      const [deletedExpense] = dailyLog.unexpectedExpenses.splice(expIndex, 1);
      dailyLog.updatedAt = new Date().toISOString();

      const plan = inMemoryDb.plans[planDocId] as MonthlyPlan | undefined;
      if (plan && deletedExpense) {
        plan.actualSpent = Math.max(0, Math.round((plan.actualSpent - deletedExpense.amount) * 100) / 100);
        plan.savedAmount = Math.round((plan.savedAmount + deletedExpense.amount) * 100) / 100;
        plan.updatedAt = new Date().toISOString();
      }

      return { dailyLog, deletedExpense: deletedExpense! };
    }
  }
}

