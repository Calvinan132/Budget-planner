import { Router } from 'express';
import { GoalController } from '../controllers/goalController';
import { authMiddleware } from '../middlewares/authMiddleware';
import { validateRequest } from '../middlewares/zodValidator';
import { syncGoalsSchema } from '../models/goal.model';

const router = Router();

router.use(authMiddleware);

// GET /api/goals - Get user's savings goals
router.get('/', GoalController.getGoals);

// PUT /api/goals - Sync user's savings goals list
router.put('/', validateRequest(syncGoalsSchema, 'body'), GoalController.syncGoals);

export default router;
