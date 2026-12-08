import { Request, Response, NextFunction } from 'express';
import { auth } from '../config/firebase';
import { env } from '../config/env';
import { HTTP_STATUS } from '../constants/statusCodes';
import { MESSAGES } from '../constants/messages';

export interface AuthenticatedUser {
  uid: string;
  email?: string;
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthenticatedUser;
    }
  }
}

export const authMiddleware = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
  const authHeader = req.headers.authorization;

  // Never allow auth bypass in production
  if (env.DEV_AUTH_BYPASS && env.NODE_ENV !== 'production') {
    // Development mode: Lấy user ID thật của người dùng được gửi từ App
    const devUid =
      (req.headers['x-user-id'] as string) ||
      (req.headers['x-dev-user-id'] as string);

    if (devUid && devUid.trim() !== '') {
      req.user = {
        uid: devUid,
        email: (req.headers['x-user-email'] as string) || `${devUid}@gmail.com`,
      };
      return next();
    }

    // Cho phép token dev_bypass_token hoặc mock token từ Flow Monitor Web
    if (authHeader && (authHeader.includes('dev_bypass_token') || authHeader.includes('mock_token'))) {
      req.user = {
        uid: 'dev_user_monitor',
        email: 'dev_user_monitor@gmail.com',
      };
      return next();
    }
  }

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    res.status(HTTP_STATUS.UNAUTHORIZED).json({
      success: false,
      message: MESSAGES.USER.UNAUTHORIZED,
    });
    return;
  }

  const token = authHeader.split('Bearer ')[1]?.trim();

  if (!token) {
    res.status(HTTP_STATUS.UNAUTHORIZED).json({
      success: false,
      message: MESSAGES.USER.UNAUTHORIZED,
    });
    return;
  }

  try {
    const decodedToken = await auth.verifyIdToken(token);
    req.user = {
      uid: decodedToken.uid,
      email: decodedToken.email,
    };
    next();
  } catch (error) {
    console.error('[AuthMiddleware] Token verification failed:', error);
    res.status(HTTP_STATUS.UNAUTHORIZED).json({
      success: false,
      message: MESSAGES.USER.UNAUTHORIZED,
    });
  }
};
