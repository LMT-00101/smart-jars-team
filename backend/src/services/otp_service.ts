import { createHash, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { AppError, BadRequestError, ConflictError, TooManyRequestsError } from '../errors';
import type { Clock } from './clock';
import type { SmsGateway } from './sms_gateway';
import { phoneSchema } from './schemas';

export const OTP_LENGTH = 6;
export const OTP_TTL_SECONDS = 5 * 60;
export const OTP_RESEND_SECONDS = 30;
export const OTP_MAX_ATTEMPTS = 5;
export const VERIFICATION_TTL_SECONDS = 10 * 60;

export const otpRequestSchema = z.strictObject({ phone: phoneSchema });
export const otpVerifySchema = z.strictObject({
  phone: phoneSchema,
  code: z.string().regex(/^\d{6}$/, 'Code must be 6 digits'),
});

export interface OtpChallenge {
  expiresInSeconds: number;
  resendAfterSeconds: number;
  /** Only present with the mock SMS gateway (demo). */
  demoCode?: string;
}

export interface OtpVerification {
  verified: true;
  verifiedUntil: string;
}

/**
 * `phoneVerifications/{phone}`: pending OTP (hashed) or a verified mark consumed by `POST /users`.
 */
export const verifications = () => db.collection('phoneVerifications');

export function hashCode(salt: string, code: string): string {
  return createHash('sha256').update(salt).update(code).digest('hex');
}

export function codeMatches(data: DocumentData, code: string): boolean {
  const expected = Buffer.from(String(data.codeHash), 'hex');
  const actual = Buffer.from(hashCode(String(data.salt), code), 'hex');
  return expected.length === actual.length && timingSafeEqual(expected, actual);
}

export function millis(value: unknown): number | null {
  return value instanceof Timestamp ? value.toMillis() : null;
}

/** True when `phone` holds a verification mark still valid at `now`. */
export function isVerified(data: DocumentData | undefined, now: Date): boolean {
  const until = millis(data?.verifiedUntil);
  return until !== null && until > now.getTime();
}

export async function requestOtp(
  phone: string,
  deps: { smsGateway: SmsGateway; clock: Clock },
): Promise<OtpChallenge> {
  const now = deps.clock();
  const ref = verifications().doc(phone);
  const accountRef = db.collection('accounts').doc(phone);
  const code = randomInt(0, 10 ** OTP_LENGTH).toString().padStart(OTP_LENGTH, '0');

  await db.runTransaction(async (tx) => {
    const [snap, account] = await tx.getAll(ref, accountRef);
    if (account?.exists) {
      throw new ConflictError('phone_taken', 'This phone number is already registered');
    }
    const lastSent = millis(snap?.get('lastSentAt'));
    if (lastSent !== null) {
      const waitMs = lastSent + OTP_RESEND_SECONDS * 1000 - now.getTime();
      if (waitMs > 0) {
        const seconds = Math.ceil(waitMs / 1000);
        throw new TooManyRequestsError(
          'otp_resend_too_soon',
          `Wait ${seconds} seconds before requesting a new code`,
          seconds,
        );
      }
    }
    const salt = randomBytes(16).toString('hex');
    tx.set(ref, {
      codeHash: hashCode(salt, code),
      salt,
      expiresAt: Timestamp.fromMillis(now.getTime() + OTP_TTL_SECONDS * 1000),
      attempts: 0,
      lastSentAt: Timestamp.fromDate(now),
      verifiedUntil: null,
    });
  });

  const delivery = await deps.smsGateway.sendOtp(phone, code);
  return {
    expiresInSeconds: OTP_TTL_SECONDS,
    resendAfterSeconds: OTP_RESEND_SECONDS,
    ...(delivery.demoCode ? { demoCode: delivery.demoCode } : {}),
  };
}

export async function verifyOtp(
  phone: string,
  code: string,
  deps: { clock: Clock },
): Promise<OtpVerification> {
  const now = deps.clock();
  const ref = verifications().doc(phone);

  // Errors that must still persist the attempt counter are returned, not thrown,
  // because throwing inside runTransaction discards its writes.
  const outcome = await db.runTransaction<OtpVerification | AppError>(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.data();
    if (!data) return new BadRequestError('otp_not_requested', 'Request a code first');

    if (!data.codeHash) {
      if (isVerified(data, now)) {
        return { verified: true, verifiedUntil: new Date(millis(data.verifiedUntil)!).toISOString() };
      }
      return new BadRequestError('otp_not_requested', 'Request a code first');
    }

    const attempts = Number(data.attempts ?? 0);
    if (attempts >= OTP_MAX_ATTEMPTS) {
      return new TooManyRequestsError('otp_too_many_attempts', 'Too many wrong codes; request a new code');
    }
    if ((millis(data.expiresAt) ?? 0) <= now.getTime()) {
      return new BadRequestError('otp_expired', 'The code has expired; request a new code');
    }
    if (!codeMatches(data, code)) {
      const used = attempts + 1;
      tx.update(ref, { attempts: used });
      if (used >= OTP_MAX_ATTEMPTS) {
        return new TooManyRequestsError('otp_too_many_attempts', 'Too many wrong codes; request a new code');
      }
      return new BadRequestError(
        'otp_invalid',
        `Wrong code; ${OTP_MAX_ATTEMPTS - used} attempts left`,
      );
    }

    const verifiedUntil = new Date(now.getTime() + VERIFICATION_TTL_SECONDS * 1000);
    tx.update(ref, {
      codeHash: null,
      salt: null,
      verifiedUntil: Timestamp.fromDate(verifiedUntil),
    });
    return { verified: true, verifiedUntil: verifiedUntil.toISOString() };
  });

  if (outcome instanceof AppError) throw outcome;
  return outcome;
}
