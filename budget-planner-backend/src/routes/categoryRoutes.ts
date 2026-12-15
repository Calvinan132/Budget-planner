import { Router } from 'express';
import { CategoryController } from '../controllers/categoryController';
import { authMiddleware } from '../middlewares/authMiddleware';
import { validateRequest } from '../middlewares/zodValidator';
import { syncCategoriesSchema } from '../models/category.model';

const router = Router();

router.use(authMiddleware);

router.get('/', CategoryController.getCategories);
router.put('/', validateRequest(syncCategoriesSchema, 'body'), CategoryController.syncCategories);

export default router;
