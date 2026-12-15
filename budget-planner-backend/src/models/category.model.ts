import { z } from 'zod';

export interface CustomCategoryItem {
  id: string;
  name: string;
  iconKey: string;
  colorValue: number;
}

export const customCategoryItemSchema = z.object({
  id: z.string().min(1).max(64),
  name: z.string().trim().min(1).max(40),
  iconKey: z.string().min(1).max(40),
  colorValue: z.number().int(),
});

export const syncCategoriesSchema = z.object({
  categories: z.array(customCategoryItemSchema).max(30),
});

export type SyncCategoriesDTO = z.infer<typeof syncCategoriesSchema>;
