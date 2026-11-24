/**
 * "Quên mật khẩu": reset the password of a registered phone number with an SMS code.
 *
 * - Separate document from the sign-up OTP: `phoneVerifications/{phone}_resetPassword` (`purpose: resetPassword`).
 * - No account enumeration: the request always answers the same 200 and the same rate limits apply whether the
 *   number is registered or not; a code is only created and sent when `accounts/{phone}` exists. (Demo only:
 *   the mock SMS gateway returns `demoCode`, which is absent for unknown numbers.)
 * - Codes expire after 5 minutes, are locked after 5 wrong tries and can be used once.
 * - Success: new password, every session revoked, a notification for the user.
 */
import { randomBytes, randomInt } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { AppError, BadRequestError, TooManyRequestsError } from '../errors';
import type { Clock } from './clock';
import { notificationsCol } from './ledger';
import { codeMatches, hashCode, millis, OTP_LENGTH, OTP_MAX_ATTEMPTS, OTP_TTL_SECONDS, verifications } from './otp_service';
import type { PasswordAdmin } from './password_admin';
import { isStrongPassword, phoneSchema } from './schemas';
import type { SmsGateway } from './sms_gateway';

export const RESET_RESEND_SECONDS = 60;
export const RESET_MAX_PER_HOUR = 5;
const HOUR_MS = 60 * 60 * 1000;

export const GENERIC_RESET_MESSAGE = 'Nếu số điện thoại đã đăng ký, mã xác minh đã được gửi.';
export const RESET_FAILED_MESSAGE = 'Chưa đặt lại được mật khẩu, vui lòng xin mã mới.';

export const forgotPasswordRequestSchema = z.strictObject({ phone: phoneSchema });
export const forgotPasswordResetSchema = z.strictObject({
  phone: phoneSchema,
  otp: z.string().regex(/^\d{6}$/, 'otp must be 6 digits'),
  newPassword: z.string().min(1).max(128),
});
export type ForgotPasswordResetInput = z.infer<typeof forgotPasswordResetSchema>;

export interface ResetChallenge {
  message: string;
  expiresInSeconds: number;
  resendAfterSeconds: number;
  /** Only with the mock SMS gateway, only when a code was really sent. */
  demoCode?: string;
}

export const resetDoc = (phone: string) => verifications().doc(`${phone}_resetPassword`);
const accountDoc = (phone: string) => db.collection('accounts').doc(phone);

const rateLimited = (seconds: number) =>
  new TooManyRequestsError('rate_limited', `Try again in ${seconds} seconds`, Math.max(1, seconds));

export async function requestPasswordReset(
  phone: string,
  deps: { smsGateway: SmsGateway; clock: Clock },
): Promise<ResetChallenge> {
  const now = deps.clock();
  const nowMs = now.getTime();
  const code = randomInt(0, 10 ** OTP_LENGTH).toString().padStart(OTP_LENGTH, '0');

  const registered = await db.runTransaction(async (tx) => {
    const [snap, account] = await tx.getAll(resetDoc(phone), accountDoc(phone));
    // The same limits for every number, registered or not.
    const recent = ((snap?.get('sentAt') as Timestamp[] | undefined) ?? [])
      .map((t) => t.toMillis())
      .filter((t) => t > nowMs - HOUR_MS)
      .sort((a, b) => a - b);
    const last = recent.at(-1);
    if (last !== undefined && nowMs - last < RESET_RESEND_SECONDS * 1000) {
      throw rateLimited(Math.ceil((last + RESET_RESEND_SECONDS * 1000 - nowMs) / 1000));
    }
    if (recent.length >= RESET_MAX_PER_HOUR) {
      throw rateLimited(Math.ceil((recent[0]! + HOUR_MS - nowMs) / 1000));
    }
    const sentAt = [...recent, nowMs].map((t) => Timestamp.fromMillis(t));
    const exists = account?.exists === true;
    if (exists) {
      const salt = randomBytes(16).toString('hex');
      tx.set(resetDoc(phone), {
        purpose: 'resetPassword',
        sentAt,
        codeHash: hashCode(salt, code),
        salt,
        expiresAt: Timestamp.fromMillis(nowMs + OTP_TTL_SECONDS * 1000),
        attempts: 0,
        usedAt: null,
      });
    } else {
      tx.set(resetDoc(phone), { purpose: 'resetPassword', sentAt, codeHash: null, salt: null });
    }
    return exists;
  });

  const challenge: ResetChallenge = {
    message: GENERIC_RESET_MESSAGE,
    expiresInSeconds: OTP_TTL_SECONDS,
    resendAfterSeconds: RESET_RESEND_SECONDS,
  };
  if (!registered) return challenge;
  const delivery = await deps.smsGateway.sendOtp(phone, code);
  return delivery.demoCode ? { ...challenge, demoCode: delivery.demoCode } : challenge;
}

const otpInvalid = (message = 'Wrong or unknown code') => new BadRequestError('otp_invalid', message);
const tooManyAttempts = () =>
  new TooManyRequestsError('too_many_attempts', 'Too many wrong codes; request a new code');

export async function resetPassword(
  input: ForgotPasswordResetInput,
  deps: { clock: Clock; passwordAdmin: PasswordAdmin },
): Promise<{ reset: true }> {
  if (!isStrongPassword(input.newPassword)) {
    throw new AppError(422, 'weak_password', 'Password must have at least 8 characters with letters and digits');
  }
  const now = deps.clock();
  const ref = resetDoc(input.phone);

  // Errors that must keep the attempt counter are returned, not thrown (a throw discards the writes).
  const outcome = await db.runTransaction<string | AppError>(async (tx) => {
    const [snap, account] = await tx.getAll(ref, accountDoc(input.phone));
    const data = snap?.data();
    const uid = account?.get('uid') as string | undefined;
    // Unknown number, no code requested, or code already used: same answer.
    if (!data?.codeHash || !uid) return otpInvalid();

    const attempts = Number(data.attempts ?? 0);
    if (attempts >= OTP_MAX_ATTEMPTS) return tooManyAttempts();
    if ((millis(data.expiresAt) ?? 0) <= now.getTime()) {
      return new BadRequestError('otp_expired', 'The code has expired; request a new code');
    }
    if (!codeMatches(data, input.otp)) {
      const used = attempts + 1;
      tx.update(ref, { attempts: used });
      return used >= OTP_MAX_ATTEMPTS
        ? tooManyAttempts()
        : otpInvalid(`Wrong code; ${OTP_MAX_ATTEMPTS - used} attempts left`);
    }
    // One use only: consumed before touching the account.
    tx.update(ref, { codeHash: null, salt: null, usedAt: Timestamp.fromDate(now) });
    return uid;
  });
  if (outcome instanceof AppError) throw outcome;
  const uid = outcome;

  try {
    await deps.passwordAdmin.setPassword(uid, input.newPassword);
    await deps.passwordAdmin.revokeSessions(uid);
  } catch (err) {
    // Never log the password or the code.
    const code = (err as { code?: string }).code ?? 'unknown';
    console.error(`[password_reset] reset_failed: ${code}`);
    throw new AppError(503, 'reset_failed', RESET_FAILED_MESSAGE);
  }

  try {
    await notificationsCol(uid).add({
      title: 'Mật khẩu đã được đặt lại',
      body: 'Mật khẩu tài khoản của bạn vừa được đặt lại bằng mã xác minh SMS. Nếu không phải bạn, hãy liên hệ hỗ trợ.',
      read: false,
      createdAt: Timestamp.fromDate(now),
      txId: null,
    });
  } catch (err) {
    // The password is already changed: report success anyway.
    console.error(`[password_reset] notification failed: ${(err as { code?: string }).code ?? 'unknown'}`);
  }
  return { reset: true };
}
