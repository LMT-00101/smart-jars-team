import type { NextFunction, Request, Response } from 'express';
import { auth } from '../config/firebase';
import { UnauthorizedError } from '../errors';

export interface AuthUser {
  uid: string;
  email: string | null;
}

declare module 'express-serve-static-core' {
  interface Request {
    user?: AuthUser;
  }
}

/**
 * Verifies `Authorization: Bearer <Firebase ID token>` and attaches `req.user`. Revocation is checked too
 * (`checkRevoked`): after a password reset, tokens issued before it answer 401 `token_revoked`.
 */
export async function requireAuth(req: Request, _res: Response, next: NextFunction): Promise<void> {
  const header = req.header('authorization') ?? '';
  const match = /^Bearer\s+(.+)$/i.exec(header);
  const token = match?.[1]?.trim();
  if (!token) {
    throw new UnauthorizedError('unauthorized', 'Missing Authorization: Bearer <ID token> header');
  }
  try {
    const decoded = await auth.verifyIdToken(token, true);
    req.user = { uid: decoded.uid, email: decoded.email ?? null };
  } catch (err) {
    const code = (err as { code?: string }).code;
    if (code === 'auth/id-token-expired') {
      throw new UnauthorizedError('token_expired', 'ID token has expired');
    }
    if (code === 'auth/id-token-revoked') {
      throw new UnauthorizedError('token_revoked', 'ID token has been revoked; sign in again');
    }
    throw new UnauthorizedError('invalid_token', 'ID token is invalid');
  }
  next();
}

/** Returns the authenticated user; only valid behind `requireAuth`. */
export function currentUser(req: Request): AuthUser {
  if (!req.user) throw new UnauthorizedError();
  return req.user;
}
