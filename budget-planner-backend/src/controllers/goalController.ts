import { Request, Response, NextFunction } from 'express';
import { GoalService } from '../services/goalService';
import { HTTP_STATUS } from '../constants/statusCodes';
import { SyncGoalsDTO } from '../models/goal.model';

export class GoalController {
  public static getGoals = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const userId = req.financialDataId!;
      const goals = await GoalService.getGoals(userId);
      res.status(HTTP_STATUS.OK).json({
        success: true,
        data: goals,
      });
    } catch (error) {
      next(error);
    }
  };

  public static syncGoals = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const userId = req.financialDataId!;
      const body: SyncGoalsDTO = req.body;
      const goals = await GoalService.syncGoals(userId, body.goals);
      res.status(HTTP_STATUS.OK).json({
        success: true,
        data: goals,
      });
    } catch (error) {
      next(error);
    }
  };
}
