import { Request, Response, NextFunction } from 'express';
import { UserService } from '../services/userService';
import { HTTP_STATUS } from '../constants/statusCodes';
import { MESSAGES } from '../constants/messages';
import { SyncUserDTO } from '../models/user.model';
import { resetFinancialData } from '../services/financialDataService';

export class UserController {
  public static resetFinancialData = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const version = await resetFinancialData(req.user!.uid, req.body.expectedVersion);
      res.set('Cache-Control', 'no-store');
      res.status(HTTP_STATUS.OK).json({ success: true, data: { version } });
    } catch (error) {
      next(error);
    }
  };

  public static syncUser = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const userId = req.user!.uid;
      const data: SyncUserDTO = req.body;

      const userProfile = await UserService.syncUserProfile(userId, data);

      res.status(HTTP_STATUS.OK).json({
        success: true,
        message: MESSAGES.USER.SYNC_SUCCESS,
        data: userProfile,
      });
    } catch (error) {
      next(error);
    }
  };

  public static getProfile = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const userId = req.user!.uid;
      const userProfile = await UserService.getUserProfile(userId);

      res.status(HTTP_STATUS.OK).json({
        success: true,
        data: userProfile,
      });
    } catch (error) {
      next(error);
    }
  };
}
