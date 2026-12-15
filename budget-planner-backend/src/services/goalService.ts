import { savingsGoalsDocRef } from '../config/firestorePaths';
import { inMemoryDb } from '../config/inMemoryDb';
import { SavingsGoalItem } from '../models/goal.model';

export class GoalService {
  public static async getGoals(userId: string): Promise<SavingsGoalItem[]> {
    try {
      const doc = await savingsGoalsDocRef(userId).get();
      if (doc.exists) {
        const data = doc.data();
        const goals = Array.isArray(data?.goals) ? (data.goals as SavingsGoalItem[]) : [];
        inMemoryDb.goals[userId] = goals;
        return goals;
      }
      return (inMemoryDb.goals[userId] as SavingsGoalItem[] | undefined) ?? [];
    } catch (error) {
      console.warn('[GoalService] Firestore getGoals failed, using inMemoryDb:', error);
      return (inMemoryDb.goals[userId] as SavingsGoalItem[] | undefined) ?? [];
    }
  }

  public static async syncGoals(userId: string, goals: SavingsGoalItem[]): Promise<SavingsGoalItem[]> {
    const now = new Date().toISOString();
    inMemoryDb.goals[userId] = goals;

    try {
      await savingsGoalsDocRef(userId).set(
        {
          userId,
          goals,
          updatedAt: now,
        },
        { merge: true },
      );
    } catch (error) {
      console.warn('[GoalService] Firestore syncGoals failed, kept in inMemoryDb:', error);
    }

    return goals;
  }
}
