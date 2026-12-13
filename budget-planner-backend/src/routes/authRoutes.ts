import { Request, Response, Router } from 'express';
import { z } from 'zod';
import { HTTP_STATUS } from '../constants/statusCodes';
import { AppError } from '../middlewares/errorHandler';
import { validateRequest } from '../middlewares/zodValidator';
import { getPasswordAccount, getUsername, sendOtp, setUsername, signInWithUsername, verifyOtp } from '../services/accountAuthService';

const router = Router();
const username = z.string().trim().toLowerCase().regex(/^[a-z0-9_]{3,24}$/);
const nameSchema = z.object({ username });
const verificationSchema = nameSchema.extend({ code: z.string().regex(/^\d{6}$/) });
const signInSchema = nameSchema.extend({ password: z.string().min(1).max(4096) });

function handle(handler: (req: Request, res: Response) => Promise<void>) {
  return async (req: Request, res: Response) => {
    res.set('Cache-Control', 'no-store');
    try {
      await handler(req, res);
    } catch (error) {
      if (error instanceof AppError) {
        res.status(error.statusCode).json({ success: false, message: error.message });
        return;
      }
      // Credential payloads, upstream responses and OTPs must stay out of logs.
      console.error('[AccountAuth] Request failed:', req.path);
      res.status(HTTP_STATUS.SERVICE_UNAVAILABLE).json({
        success: false,
        message: 'Dịch vụ xác thực tạm thời chưa khả dụng. Vui lòng thử lại.',
      });
    }
  };
}

router.post('/otp/send', handle(async (req, res) => {
  const account = await getPasswordAccount(req.headers.authorization);
  if (!account.emailVerified) await sendOtp(account.uid, account.email);
  res.json({ success: true, data: { alreadyVerified: account.emailVerified } });
}));

router.post('/otp/verify', validateRequest(verificationSchema), handle(async (req, res) => {
  const account = await getPasswordAccount(req.headers.authorization);
  if (!account.emailVerified) {
    await verifyOtp(account.uid, account.email, req.body.code, req.body.username);
  }
  res.json({ success: true });
}));

router.post('/username/sign-in', validateRequest(signInSchema), handle(async (req, res) => {
  const customToken = await signInWithUsername(req.body.username, req.body.password);
  res.json({ success: true, data: { customToken } });
}));

router.get('/username', handle(async (req, res) => {
  const account = await getPasswordAccount(req.headers.authorization);
  if (!account.emailVerified) {
    throw new AppError('Hãy xác minh email trước khi tiếp tục.', HTTP_STATUS.FORBIDDEN);
  }
  res.json({ success: true, data: { username: await getUsername(account.uid) } });
}));

router.put('/username', validateRequest(nameSchema), handle(async (req, res) => {
  const account = await getPasswordAccount(req.headers.authorization);
  if (!account.emailVerified) {
    throw new AppError('Hãy xác minh email trước khi tiếp tục.', HTTP_STATUS.FORBIDDEN);
  }
  await setUsername(account.uid, req.body.username);
  res.json({ success: true });
}));

export default router;
