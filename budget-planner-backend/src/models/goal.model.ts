import { z } from 'zod';

export const savingsGoalItemSchema = z.object({
  id: z.string().min(1),
  title: z.string().min(1).max(120),
  targetAmount: z.number().min(0),
  savedAmount: z.number().min(0).default(0),
  iconCodePoint: z.number().int().optional(),
  colorValue: z.number().int().optional(),
  isActive: z.boolean().default(false),
});

export const syncGoalsSchema = z.object({
  goals: z.array(savingsGoalItemSchema),
});

export type SavingsGoalItem = z.infer<typeof savingsGoalItemSchema>;
export type SyncGoalsDTO = z.infer<typeof syncGoalsSchema>;
