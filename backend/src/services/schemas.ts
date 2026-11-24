import { z } from 'zod';

/** Vietnamese mobile number, also the account number: 10 digits starting with 0. */
export const phoneSchema = z.string().regex(/^0\d{9}$/, 'Phone must be 10 digits starting with 0');

/** Minimum password length (same rule as the app's sign-up validator). */
export const MIN_PASSWORD_LENGTH = 8;

/** Sign-up password rule: at least 8 characters with both letters and digits. */
export const isStrongPassword = (value: string): boolean =>
  value.length >= MIN_PASSWORD_LENGTH && /[A-Za-zÀ-ỹ]/.test(value) && /\d/.test(value);
