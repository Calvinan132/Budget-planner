import { Request, Response, NextFunction } from 'express';
import { HTTP_STATUS } from '../constants/statusCodes';
import { CategoryService } from '../services/categoryService';
import { SyncCategoriesDTO } from '../models/category.model';

export class CategoryController {
  public static getCategories = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const uid = req.user!.uid;
      const categories = await CategoryService.getCategories(uid);
      res.status(HTTP_STATUS.OK).json({
        success: true,
        message: 'Custom categories retrieved successfully',
        data: categories,
      });
    } catch (error) {
      next(error);
    }
  };

  public static syncCategories = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const uid = req.user!.uid;
      const { categories } = req.body as SyncCategoriesDTO;
      const saved = await CategoryService.syncCategories(uid, categories);
      res.status(HTTP_STATUS.OK).json({
        success: true,
        message: 'Custom categories synced successfully',
        data: saved,
      });
    } catch (error) {
      next(error);
    }
  };
}
