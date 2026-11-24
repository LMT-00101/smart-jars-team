/**
 * Admin operations on Firebase Auth accounts used by the password reset. Behind an interface so tests can
 * simulate failures (`createApp({ passwordAdmin })`), like the bank / SMS / carrier gateways.
 */
import { auth } from '../config/firebase';

export interface PasswordAdmin {
  setPassword(uid: string, password: string): Promise<void>;
  /** Signs the user out everywhere: refresh tokens stop working, ID tokens are rejected by `requireAuth`. */
  revokeSessions(uid: string): Promise<void>;
}

export class FirebasePasswordAdmin implements PasswordAdmin {
  async setPassword(uid: string, password: string): Promise<void> {
    await auth.updateUser(uid, { password });
  }

  async revokeSessions(uid: string): Promise<void> {
    await auth.revokeRefreshTokens(uid);
  }
}
