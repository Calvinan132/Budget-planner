import { Router } from 'express';
import { z } from 'zod';
import { UserController } from '../controllers/userController';
import { authMiddleware, firebaseAuthMiddleware } from '../middlewares/authMiddleware';
import { validateRequest } from '../middlewares/zodValidator';
import { syncUserSchema } from '../models/user.model';

const router = Router();

router.post(
  '/reset-financial-data',
  firebaseAuthMiddleware,
  validateRequest(z.object({
    confirm: z.literal(true),
    expectedVersion: z.union([z.literal('0'), z.string().uuid()]),
  })),
  UserController.resetFinancialData,
);

router.use(authMiddleware);

// GET /api/users/profile - Get current user profile
router.get('/profile', UserController.getProfile);

// POST /api/users/sync - Upsert user profile & save FCM token
router.post('/sync', validateRequest(syncUserSchema, 'body'), UserController.syncUser);

export default router;
