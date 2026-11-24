import request from 'supertest';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { authEmailForPhone } from '../src/services/auth_identity';
import type { PasswordAdmin } from '../src/services/password_admin';
import { FirebasePasswordAdmin } from '../src/services/password_admin';
import { GENERIC_RESET_MESSAGE, RESET_FAILED_MESSAGE } from '../src/services/password_reset_service';
import { fakeClock, registerUser, resetEmulators } from './helpers';

const PHONE = '0912345678';
const UNKNOWN = '0987654321';
const NEW_PASSWORD = 'matkhaumoi9';

/** Signs in on the Auth emulator; returns the ID token or the error message. */
async function signIn(phone: string, password: string): Promise<{ idToken?: string; error?: string }> {
  const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  const res = await fetch(
    `http://${host}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: authEmailForPhone(phone), password, returnSecureToken: true }),
    },
  );
  const body = (await res.json()) as { idToken?: string; error?: { message: string } };
  return res.ok ? { idToken: body.idToken } : { error: body.error?.message };
}

describe('Forgot password', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let token: string;
  let uid: string;

  const ask = (phone: string, a = app) => request(a).post('/api/v1/auth/forgot-password/request').send({ phone });
  const reset = (body: object, a = app) => request(a).post('/api/v1/auth/forgot-password/reset').send(body);
  const resetDoc = (phone: string) => db.doc(`phoneVerifications/${phone}_resetPassword`).get();
  /** Requests a code for PHONE and returns it. */
  const code = async () => {
    const res = await ask(PHONE).expect(200);
    return res.body.demoCode as string;
  };
  const wrong = (otp: string) => (otp === '000000' ? '111111' : '000000');

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(new Date('2026-11-22T03:00:00Z'));
    app = createApp({ clock });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
  });

  afterEach(() => vi.restoreAllMocks());

  it('resets the password: new one works, old one and old tokens do not, notification written', async () => {
    const otp = await code();
    expect(otp).toMatch(/^\d{6}$/);
    // Revocation has a 1-second granularity: make the old token clearly older.
    await new Promise((resolve) => setTimeout(resolve, 1100));

    const res = await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD });

    expect(res.status).toBe(200);
    expect(res.body).toEqual({ reset: true });
    const old = await request(app).get('/api/v1/users/me').set('Authorization', `Bearer ${token}`);
    expect(old.status).toBe(401);
    expect(old.body.error).toBe('token_revoked');

    expect((await signIn(PHONE, 'secret123')).error).toBeDefined();
    const fresh = await signIn(PHONE, NEW_PASSWORD);
    expect(fresh.idToken).toBeDefined();
    await request(app).get('/api/v1/users/me').set('Authorization', `Bearer ${fresh.idToken}`).expect(200);

    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      { title: 'Mật khẩu đã được đặt lại', read: false, txId: null },
    ]);
    const doc = await resetDoc(PHONE);
    expect(doc.get('codeHash')).toBeNull();
    expect(doc.get('usedAt')).not.toBeNull();
  });

  it('a code works only once', async () => {
    const otp = await code();
    await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD }).expect(200);
    const again = await reset({ phone: PHONE, otp, newPassword: 'khac12345' });
    expect(again.status).toBe(400);
    expect(again.body.error).toBe('otp_invalid');
  });

  it('wrong code → 400 otp_invalid and counted', async () => {
    const otp = await code();
    const res = await reset({ phone: PHONE, otp: wrong(otp), newPassword: NEW_PASSWORD });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('otp_invalid');
    expect((await resetDoc(PHONE)).get('attempts')).toBe(1);
  });

  it('expired after 5 minutes → 400 otp_expired', async () => {
    const otp = await code();
    clock.advance(5 * 60 * 1000);
    const res = await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('otp_expired');
  });

  it('5 wrong codes lock it: 429 too_many_attempts, even with the right code', async () => {
    const otp = await code();
    const statuses: number[] = [];
    for (let i = 0; i < 5; i++) {
      statuses.push((await reset({ phone: PHONE, otp: wrong(otp), newPassword: NEW_PASSWORD })).status);
    }
    expect(statuses).toEqual([400, 400, 400, 400, 429]);
    const right = await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD });
    expect(right.status).toBe(429);
    expect(right.body.error).toBe('too_many_attempts');
    expect((await signIn(PHONE, 'secret123')).idToken).toBeDefined();
  });

  it('unregistered number: same 200 answer, no code stored or sent, reset → otp_invalid', async () => {
    const known = await ask(PHONE).expect(200);
    const unknown = await ask(UNKNOWN).expect(200);

    const { demoCode, ...knownWithoutDemo } = known.body as { demoCode: string };
    expect(demoCode).toBeDefined();
    expect(unknown.body).toEqual(knownWithoutDemo);
    expect(unknown.body).toEqual({ message: GENERIC_RESET_MESSAGE, expiresInSeconds: 300, resendAfterSeconds: 60 });
    expect((await resetDoc(UNKNOWN)).get('codeHash')).toBeNull();

    const res = await reset({ phone: UNKNOWN, otp: '123456', newPassword: NEW_PASSWORD });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('otp_invalid');
  });

  it('rate limit: one request per 60 s, for any number, with Retry-After', async () => {
    for (const phone of [PHONE, UNKNOWN]) {
      await ask(phone).expect(200);
      clock.advance(20_000);
      const res = await ask(phone);
      expect(res.status).toBe(429);
      expect(res.body.error).toBe('rate_limited');
      expect(res.headers['retry-after']).toBe('40');
    }
    clock.advance(40_000);
    await ask(PHONE).expect(200);
  });

  it('rate limit: at most 5 requests per hour, then allowed again', async () => {
    for (let i = 0; i < 5; i++) {
      await ask(UNKNOWN).expect(200);
      clock.advance(61_000);
    }
    const res = await ask(UNKNOWN);
    expect(res.status).toBe(429);
    expect(res.body.error).toBe('rate_limited');
    // The first request was 5 × 61 s ago: it leaves the window after 3600 − 305 s.
    expect(res.headers['retry-after']).toBe(String(3600 - 5 * 61));

    clock.advance(60 * 60 * 1000);
    await ask(UNKNOWN).expect(200);
  });

  it.each(['abcdefgh', '12345678', 'abc123', ''])('weak password %j → 422 weak_password', async (password) => {
    const otp = await code();
    const res = await reset({ phone: PHONE, otp, newPassword: password });
    expect(res.status).toBe(422);
    expect(['weak_password', 'validation_error']).toContain(res.body.error);
    if (password !== '') expect(res.body.error).toBe('weak_password');
    // The code is still usable.
    await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD }).expect(200);
  });

  it.each([
    ['bad otp format', { phone: PHONE, otp: '12ab56', newPassword: NEW_PASSWORD }],
    ['bad phone', { phone: '123', otp: '123456', newPassword: NEW_PASSWORD }],
    ['extra field', { phone: PHONE, otp: '123456', newPassword: NEW_PASSWORD, uid: 'x' }],
  ])('422 validation_error: %s', async (_name, body) => {
    const res = await reset(body);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it('does not touch the sign-up OTP document', async () => {
    await request(app).post('/api/v1/auth/otp/request').send({ phone: UNKNOWN }).expect(200);
    await ask(UNKNOWN).expect(200);
    const signup = await db.doc(`phoneVerifications/${UNKNOWN}`).get();
    expect(signup.get('codeHash')).toEqual(expect.any(String));
    expect((await resetDoc(UNKNOWN)).get('purpose')).toBe('resetPassword');
  });

  describe('auth failure after the code was consumed', () => {
    const failing = (which: 'setPassword' | 'revokeSessions'): PasswordAdmin => {
      const real = new FirebasePasswordAdmin();
      return {
        setPassword: (u, p) =>
          which === 'setPassword' ? Promise.reject(Object.assign(new Error('x'), { code: 'auth/internal-error' })) : real.setPassword(u, p),
        revokeSessions: (u) =>
          which === 'revokeSessions'
            ? Promise.reject(Object.assign(new Error('x'), { code: 'auth/internal-error' }))
            : real.revokeSessions(u),
      };
    };

    it.each(['setPassword', 'revokeSessions'] as const)('%s fails → 503 reset_failed, logged without secrets', async (which) => {
      const errors = vi.spyOn(console, 'error').mockImplementation(() => {});
      const broken = createApp({ clock, passwordAdmin: failing(which) });
      const otp = (await ask(PHONE, broken).expect(200)).body.demoCode as string;

      const res = await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD }, broken);

      expect(res.status).toBe(503);
      expect(res.body).toEqual({ error: 'reset_failed', message: RESET_FAILED_MESSAGE });
      const logged = JSON.stringify(errors.mock.calls);
      expect(logged).toContain('reset_failed');
      expect(logged).not.toContain(NEW_PASSWORD);
      expect(logged).not.toContain(otp);
      // The code is used up: the user must ask for a new one.
      const again = await reset({ phone: PHONE, otp, newPassword: NEW_PASSWORD }, broken);
      expect(again.body.error).toBe('otp_invalid');
    });
  });

  it('other valid tokens still pass the middleware', async () => {
    await request(app).get('/api/v1/users/me').set('Authorization', `Bearer ${token}`).expect(200);
  });
});
