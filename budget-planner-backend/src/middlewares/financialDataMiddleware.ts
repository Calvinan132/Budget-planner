import { NextFunction, Request, Response } from 'express';
import { HTTP_STATUS } from '../constants/statusCodes';
import { dataVersionHeader, financialDataId, initialDataVersion, readFinancialDataState, resetFinancialData } from '../services/financialDataService';

declare global {
  namespace Express {
    interface Request {
      financialDataId?: string;
    }
  }
}

export const financialDataMiddleware = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
  const user = req.user!;
  if (user.developmentBypass) {
    req.financialDataId = user.uid;
    next();
    return;
  }

  try {
    const state = await readFinancialDataState(user.uid);
    // A reset already authorized by this account can resume after a timeout or restart.
    let version = state.version;
    if (state.pending) {
      try {
        version = await resetFinancialData(user.uid, state.version);
      } catch {
        res.set(dataVersionHeader, state.version);
        res.status(HTTP_STATUS.SERVICE_UNAVAILABLE).json({
          success: false,
          code: 'FINANCIAL_RESET_PENDING',
          message: 'Dữ liệu đang được đặt lại. Vui lòng thử lại.',
        });
        return;
      }
    }
    res.set(dataVersionHeader, version);
    if ((req.get(dataVersionHeader) ?? initialDataVersion) !== version) {
      res.status(HTTP_STATUS.CONFLICT).json({
        success: false,
        code: 'FINANCIAL_DATA_CHANGED',
        message: 'Dữ liệu tài chính đã được đặt lại.',
      });
      return;
    }
    req.financialDataId = financialDataId(user.uid, version);
    next();
  } catch (error) {
    next(error);
  }
};
