import { Router } from 'express';
import { PlanController } from '../controllers/planController';
import { authMiddleware } from '../middlewares/authMiddleware';
import { financialDataMiddleware } from '../middlewares/financialDataMiddleware';
import { validateRequest } from '../middlewares/zodValidator';
import { createPlanSchema, updatePlanSchema } from '../models/plan.model';

const router = Router();

router.use(authMiddleware, financialDataMiddleware);

// POST /api/plans - Create master budget for a month
router.post('/', validateRequest(createPlanSchema, 'body'), PlanController.createPlan);

// GET /api/plans/current - Retrieve active plan for current month
router.get('/current', PlanController.getCurrentPlan);

// PUT /api/plans/current - Update items in the master plan
router.put('/current', validateRequest(updatePlanSchema, 'body'), PlanController.updateCurrentPlan);

// POST /api/plans/clone-previous - Clone plan from previous month
router.post('/clone-previous', PlanController.clonePreviousPlan);

export default router;
