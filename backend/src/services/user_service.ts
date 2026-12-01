import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { ConflictError, ForbiddenError, NotFoundError } from '../errors';
import { authEmailForPhone } from './auth_identity';
import { isVerified, verifications } from './otp_service';
import { phoneSchema } from './schemas';
import { toIso } from './timestamps';

export const createUserSchema = z.strictObject({
  displayName: z.string().trim().min(1).max(50),
  phone: phoneSchema,
  /** Real email: profile info only (sign-in uses the phone number). */
  email: z.email().max(254),
});
export type CreateUserInput = z.infer<typeof createUserSchema>;

/** About 512 KiB of image as base64; keeps the user document well under Firestore's 1 MiB limit. */
export const MAX_AVATAR_BASE64_LENGTH = 700_000;

export const updateUserSchema = z
  .strictObject({
    displayName: z.string().trim().min(1).max(50).optional(),
    avatarBase64: z.string().min(1).max(MAX_AVATAR_BASE64_LENGTH).nullable().optional(),
  })
  .refine((v) => v.displayName !== undefined || v.avatarBase64 !== undefined, {
    message: 'At least one field (displayName, avatarBase64) is required',
  });
export type UpdateUserInput = z.infer<typeof updateUserSchema>;

export interface DefaultJar {
  name: string;
  icon: string;
  color: string;
  isSavings: boolean;
}

export const DEFAULT_JARS: readonly DefaultJar[] = [
  { name: 'Thiết yếu', icon: 'essentials', color: '#2E7D32', isSavings: false },
  { name: 'Khẩn cấp', icon: 'emergency', color: '#C62828', isSavings: true },
  { name: 'Du lịch', icon: 'travel', color: '#0277BD', isSavings: true },
  { name: 'Mua sắm', icon: 'shopping', color: '#AD1457', isSavings: false },
  { name: 'Học tập', icon: 'education', color: '#6A1B9A', isSavings: false },
  { name: 'Đầu tư', icon: 'invest', color: '#EF6C00', isSavings: true },
];

/**
 * Default monthly plan (6-jar method), in the order of `DEFAULT_JARS`:
 * Thiết yếu 55, Khẩn cấp 10, Du lịch 10, Mua sắm 10, Học tập 10, Đầu tư 5 (total 100).
 */
export const DEFAULT_PLAN_PERCENTS: readonly number[] = [55, 10, 10, 10, 10, 5];

export interface UserProfile {
  uid: string;
  displayName: string;
  email: string | null;
  phone: string;
  accountNo: string;
  avatarBase64: string | null;
  walletBalance: number;
  createdAt: string | null;
}

export interface AccountInfo {
  accountNo: string;
  displayName: string;
}

const users = () => db.collection('users');
const accounts = () => db.collection('accounts');

export function toProfile(uid: string, data: DocumentData): UserProfile {
  return {
    uid,
    displayName: String(data.displayName ?? ''),
    email: (data.email as string | null | undefined) ?? null,
    phone: String(data.phone ?? ''),
    accountNo: String(data.accountNo ?? ''),
    avatarBase64: (data.avatarBase64 as string | null | undefined) ?? null,
    walletBalance: Number(data.walletBalance ?? 0),
    createdAt: toIso(data.createdAt),
  };
}

/**
 * Creates `users/{uid}`, `accounts/{phone}` and the 6 default jars atomically.
 *
 * Requires that the caller's Firebase account is the internal account of `input.phone`
 * and that the phone was verified by OTP (`phoneVerifications/{phone}`), which is consumed.
 * Idempotent: if the user already exists, returns the existing profile without writing anything.
 */
export async function createUser(
  uid: string,
  tokenEmail: string | null,
  input: CreateUserInput,
  nowDate: Date,
): Promise<{ profile: UserProfile; created: boolean }> {
  const userRef = users().doc(uid);
  const accountRef = accounts().doc(input.phone);
  const verificationRef = verifications().doc(input.phone);

  return db.runTransaction(async (tx) => {
    const [userSnap, accountSnap, verificationSnap] = await tx.getAll(
      userRef,
      accountRef,
      verificationRef,
    );
    if (userSnap?.exists) {
      return { profile: toProfile(uid, userSnap.data() ?? {}), created: false };
    }
    if (tokenEmail?.toLowerCase() !== authEmailForPhone(input.phone)) {
      throw new ForbiddenError('phone_mismatch', 'The signed-in account does not belong to this phone number');
    }
    if (!isVerified(verificationSnap?.data(), nowDate)) {
      throw new ForbiddenError('phone_not_verified', 'Verify the phone number with an OTP first');
    }
    if (accountSnap?.exists && accountSnap.get('uid') !== uid) {
      throw new ConflictError('phone_taken', 'This phone number is already registered');
    }

    const now = Timestamp.fromDate(nowDate);
    const userData = {
      displayName: input.displayName,
      email: input.email,
      phone: input.phone,
      accountNo: input.phone,
      avatarBase64: null,
      walletBalance: 0,
      createdAt: now,
    };
    tx.create(userRef, userData);
    tx.set(accountRef, { uid, displayName: input.displayName });
    DEFAULT_JARS.forEach((jar, index) => {
      tx.create(userRef.collection('jars').doc(), {
        ...jar,
        balance: 0,
        order: index,
        createdAt: now,
      });
    });
    tx.delete(verificationRef);
    return { profile: toProfile(uid, userData), created: true };
  });
}

export async function getUser(uid: string): Promise<UserProfile> {
  const snap = await users().doc(uid).get();
  if (!snap.exists) throw new NotFoundError('user_not_found', 'User profile not found');
  return toProfile(uid, snap.data() ?? {});
}

export async function updateUser(uid: string, input: UpdateUserInput): Promise<UserProfile> {
  const userRef = users().doc(uid);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(userRef);
    if (!snap.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    const current = snap.data() ?? {};

    const changes: Record<string, unknown> = {};
    if (input.displayName !== undefined) changes.displayName = input.displayName;
    if (input.avatarBase64 !== undefined) changes.avatarBase64 = input.avatarBase64;
    tx.update(userRef, changes);

    const accountNo = current.accountNo as string | undefined;
    if (input.displayName !== undefined && accountNo) {
      tx.set(accounts().doc(accountNo), { uid, displayName: input.displayName }, { merge: true });
    }
    return toProfile(uid, { ...current, ...changes });
  });
}

export async function findAccount(accountNo: string): Promise<AccountInfo> {
  const snap = await accounts().doc(accountNo).get();
  if (!snap.exists) throw new NotFoundError('account_not_found', 'No account with this number');
  return { accountNo, displayName: String(snap.get('displayName') ?? '') };
}
