/**
 * Firebase Auth identifies users by an internal email derived from the phone number.
 * The user never sees it; their real email is only stored as profile info.
 * Must match `lib/core/auth_identity.dart` in the app.
 */
export const AUTH_EMAIL_DOMAIN = 'smartjars.example.com';

export function authEmailForPhone(phone: string): string {
  return `${phone}@${AUTH_EMAIL_DOMAIN}`;
}
