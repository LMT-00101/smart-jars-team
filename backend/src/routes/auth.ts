import { Router } from 'express';
import type { AppDeps } from '../deps';
import { parse } from '../middleware/validate';
import { otpRequestSchema, otpVerifySchema, requestOtp, verifyOtp } from '../services/otp_service';
import {
  forgotPasswordRequestSchema,
  forgotPasswordResetSchema,
  requestPasswordReset,
  resetPassword,
} from '../services/password_reset_service';

/** Public (no token) endpoints: sign-up phone verification and forgotten password. */
export function createAuthRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/auth/otp/request', async (req, res) => {
    const { phone } = parse(otpRequestSchema, req.body);
    res.json(await requestOtp(phone, deps));
  });

  router.post('/auth/otp/verify', async (req, res) => {
    const { phone, code } = parse(otpVerifySchema, req.body);
    res.json(await verifyOtp(phone, code, deps));
  });

  router.post('/auth/forgot-password/request', async (req, res) => {
    const { phone } = parse(forgotPasswordRequestSchema, req.body);
    res.json(await requestPasswordReset(phone, deps));
  });

  router.post('/auth/forgot-password/reset', async (req, res) => {
    const input = parse(forgotPasswordResetSchema, req.body);
    res.json(await resetPassword(input, deps));
  });

  return router;
}
