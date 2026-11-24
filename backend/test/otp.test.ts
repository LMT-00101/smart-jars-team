import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import type { SmsGateway } from '../src/services/sms_gateway';
import { createPhoneUser, fakeClock, resetEmulators, verifyPhone } from './helpers';

const PHONE = '0912345678';
const SECOND = 1000;
const MINUTE = 60 * SECOND;

describe('OTP (mock SMS)', () => {
  let clock: ReturnType<typeof fakeClock>;
  let app: ReturnType<typeof createApp>;

  const requestOtp = (phone = PHONE) =>
    request(app).post('/api/v1/auth/otp/request').send({ phone });
  const verifyOtp = (code: string, phone = PHONE) =>
    request(app).post('/api/v1/auth/otp/verify').send({ phone, code });
  const wrongCode = (code: string) => (code === '000000' ? '111111' : '000000');

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock();
    app = createApp({ clock });
  });

  describe('POST /api/v1/auth/otp/request', () => {
    it('needs no token and returns a 6-digit demo code', async () => {
      const res = await requestOtp();
      expect(res.status).toBe(200);
      expect(res.body).toEqual({
        expiresInSeconds: 300,
        resendAfterSeconds: 30,
        demoCode: expect.stringMatching(/^\d{6}$/),
      });
    });

    it('stores only a hash of the code', async () => {
      const res = await requestOtp();
      const data = (await db.doc(`phoneVerifications/${PHONE}`).get()).data()!;
      expect(data.codeHash).toMatch(/^[0-9a-f]{64}$/);
      expect(Object.values(data)).not.toContain(res.body.demoCode);
      expect(data.attempts).toBe(0);
    });

    it('omits demoCode with a real (non-mock) gateway', async () => {
      const realGateway: SmsGateway = { sendOtp: async () => ({}) };
      const res = await request(createApp({ clock, smsGateway: realGateway }))
        .post('/api/v1/auth/otp/request')
        .send({ phone: PHONE });
      expect(res.status).toBe(200);
      expect(res.body.demoCode).toBeUndefined();
    });

    it('rejects a malformed phone with 422', async () => {
      const res = await requestOtp('12345');
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('validation_error');
    });

    it('returns 409 phone_taken for an already registered phone', async () => {
      await db.doc(`accounts/${PHONE}`).set({ uid: 'someone', displayName: 'X' });
      const res = await requestOtp();
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('phone_taken');
    });

    it('blocks a resend within 30 seconds, allows it afterwards', async () => {
      await requestOtp().expect(200);
      clock.advance(10 * SECOND);

      const early = await requestOtp();
      expect(early.status).toBe(429);
      expect(early.body.error).toBe('otp_resend_too_soon');
      expect(early.headers['retry-after']).toBe('20');

      clock.advance(20 * SECOND);
      const later = await requestOtp();
      expect(later.status).toBe(200);
    });

    it('a new code replaces the old one and resets attempts', async () => {
      const first = await requestOtp();
      await verifyOtp(wrongCode(first.body.demoCode)).expect(400);
      clock.advance(30 * SECOND);
      const second = await requestOtp();

      const data = (await db.doc(`phoneVerifications/${PHONE}`).get()).data()!;
      expect(data.attempts).toBe(0);
      if (first.body.demoCode !== second.body.demoCode) {
        await verifyOtp(first.body.demoCode).expect(400);
      }
      await verifyOtp(second.body.demoCode).expect(200);
    });
  });

  describe('POST /api/v1/auth/otp/verify', () => {
    it('accepts the right code and marks the phone verified for 10 minutes', async () => {
      const sent = await requestOtp();
      const res = await verifyOtp(sent.body.demoCode);

      expect(res.status).toBe(200);
      expect(res.body).toEqual({
        verified: true,
        verifiedUntil: new Date(clock().getTime() + 10 * MINUTE).toISOString(),
      });
      const data = (await db.doc(`phoneVerifications/${PHONE}`).get()).data()!;
      expect(data.codeHash).toBeNull();
    });

    it('returns 400 otp_invalid for a wrong code with attempts left', async () => {
      const sent = await requestOtp();
      const res = await verifyOtp(wrongCode(sent.body.demoCode));
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('otp_invalid');
      expect(res.body.message).toContain('4 attempts left');
    });

    it('locks after 5 wrong codes, even for the right code', async () => {
      const sent = await requestOtp();
      const bad = wrongCode(sent.body.demoCode);
      for (let i = 0; i < 4; i++) await verifyOtp(bad).expect(400);

      const fifth = await verifyOtp(bad);
      expect(fifth.status).toBe(429);
      expect(fifth.body.error).toBe('otp_too_many_attempts');

      const right = await verifyOtp(sent.body.demoCode);
      expect(right.status).toBe(429);
      expect(right.body.error).toBe('otp_too_many_attempts');
    });

    it('returns 400 otp_expired after 5 minutes', async () => {
      const sent = await requestOtp();
      clock.advance(5 * MINUTE + SECOND);
      const res = await verifyOtp(sent.body.demoCode);
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('otp_expired');
    });

    it('returns 400 otp_not_requested without a prior request', async () => {
      const res = await verifyOtp('123456');
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('otp_not_requested');
    });

    it('rejects a code that is not 6 digits with 422', async () => {
      await requestOtp();
      expect((await verifyOtp('12a456')).status).toBe(422);
      expect((await verifyOtp('12345')).status).toBe(422);
    });

    it('is idempotent once verified', async () => {
      const sent = await requestOtp();
      await verifyOtp(sent.body.demoCode).expect(200);
      const again = await verifyOtp(sent.body.demoCode);
      expect(again.status).toBe(200);
      expect(again.body.verified).toBe(true);
    });
  });

  describe('sign-up gate (POST /api/v1/users)', () => {
    const body = { displayName: 'A', phone: PHONE, email: 'a@gmail.com' };

    it('refuses an unverified phone with 403 phone_not_verified', async () => {
      const { idToken } = await createPhoneUser(PHONE);
      const res = await request(app).post('/api/v1/users').set('Authorization', `Bearer ${idToken}`).send(body);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('phone_not_verified');
    });

    it('refuses a phone whose OTP was sent but not verified', async () => {
      await requestOtp().expect(200);
      const { idToken } = await createPhoneUser(PHONE);
      const res = await request(app).post('/api/v1/users').set('Authorization', `Bearer ${idToken}`).send(body);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('phone_not_verified');
    });

    it('refuses after the 10-minute verification window', async () => {
      await verifyPhone(app, PHONE);
      const { idToken } = await createPhoneUser(PHONE);
      clock.advance(10 * MINUTE + SECOND);
      const res = await request(app).post('/api/v1/users').set('Authorization', `Bearer ${idToken}`).send(body);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('phone_not_verified');
    });
  });
});
