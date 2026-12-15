import { customCategoriesDocRef } from '../config/firestorePaths';
import { inMemoryDb } from '../config/inMemoryDb';
import { CustomCategoryItem } from '../models/category.model';

export class CategoryService {
  public static async getCategories(uid: string): Promise<CustomCategoryItem[]> {
    try {
      const doc = await customCategoriesDocRef(uid).get();
      if (doc.exists) {
        const data = doc.data();
        const categories = Array.isArray(data?.categories)
          ? (data.categories as CustomCategoryItem[])
          : [];
        inMemoryDb.categories[uid] = categories;
        return categories;
      }
      return (inMemoryDb.categories[uid] as CustomCategoryItem[] | undefined) ?? [];
    } catch (error) {
      console.warn('[CategoryService] Firestore getCategories failed, using inMemoryDb:', error);
      return (inMemoryDb.categories[uid] as CustomCategoryItem[] | undefined) ?? [];
    }
  }

  public static async syncCategories(
    uid: string,
    categories: CustomCategoryItem[],
  ): Promise<CustomCategoryItem[]> {
    const now = new Date().toISOString();
    inMemoryDb.categories[uid] = categories;

    try {
      await customCategoriesDocRef(uid).set(
        {
          userId: uid,
          categories,
          updatedAt: now,
        },
        { merge: true },
      );
    } catch (error) {
      console.warn('[CategoryService] Firestore syncCategories failed, kept in inMemoryDb:', error);
    }

    return categories;
  }
}
