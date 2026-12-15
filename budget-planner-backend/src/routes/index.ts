import { Router } from 'express';
import authRoutes from './authRoutes';
import userRoutes from './userRoutes';
import planRoutes from './planRoutes';
import dailyRoutes from './dailyRoutes';
import reportRoutes from './reportRoutes';
import goalRoutes from './goalRoutes';
import categoryRoutes from './categoryRoutes';
import { flowMonitor } from '../middlewares/flowMonitorMiddleware';

const router = Router();

router.use('/auth', authRoutes);
router.use('/users', flowMonitor('backend_users'), userRoutes);
router.use('/plans', flowMonitor('backend_plans'), planRoutes);
router.use('/daily', flowMonitor('backend_daily'), dailyRoutes);
router.use('/reports', flowMonitor('backend_reports'), reportRoutes);
router.use('/goals', flowMonitor('backend_goals'), goalRoutes);
router.use('/categories', flowMonitor('backend_categories'), categoryRoutes);

export default router;
