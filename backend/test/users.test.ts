import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { createAuthUser, createPhoneUser, fakeClock, resetEmulators, verifyPhone } from './helpers';

const PHONE = '0912345678';
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('users', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;

  const signUpBody = { displayName: 'Nguyễn Văn A', phone: PHONE, email: 'a@gmail.com' };

  /** OTP-verify PHONE, then create its profile. */
  const register = async () => {
    await verifyPhone(app, PHONE);
    return request(app).post('/api/v1/users').set(auth(token)).send(signUpBody).expect(201);
  };

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock() });
    ({ idToken: token, uid } = await createPhoneUser(PHONE));
  });

  describe('POST /api/v1/users', () => {
    it('creates the profile (real email), account and 6 default jars; consumes the verification', async () => {
      await verifyPhone(app, PHONE);
      const res = await request(app).post('/api/v1/users').set(auth(token)).send(signUpBody);

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({
        uid,
        displayName: 'Nguyễn Văn A',
        email: 'a@gmail.com',
        phone: PHONE,
        accountNo: PHONE,
        avatarBase64: null,
        walletBalance: 0,
      });
      expect(Date.parse(res.body.createdAt)).not.toBeNaN();

      const account = await db.doc(`accounts/${PHONE}`).get();
      expect(account.data()).toEqual({ uid, displayName: 'Nguyễn Văn A' });
      expect((await db.doc(`phoneVerifications/${PHONE}`).get()).exists).toBe(false);

      const jars = await db.collection(`users/${uid}/jars`).orderBy('order').get();
      expect(jars.docs.map((d) => d.get('name'))).toEqual([
        'Thiết yếu',
        'Khẩn cấp',
        'Du lịch',
        'Mua sắm',
        'Học tập',
        'Đầu tư',
      ]);
      expect(jars.docs.filter((d) => d.get('isSavings')).map((d) => d.get('name'))).toEqual([
        'Khẩn cấp',
        'Du lịch',
        'Đầu tư',
      ]);
      expect(jars.docs.every((d) => d.get('balance') === 0)).toBe(true);
    });

    it('is idempotent: a second call returns 200 and creates nothing new', async () => {
      await register();
      const again = await request(app)
        .post('/api/v1/users')
        .set(auth(token))
        .send({ ...signUpBody, displayName: 'Other name' });

      expect(again.status).toBe(200);
      expect(again.body.displayName).toBe('Nguyễn Văn A');
      expect((await db.collection(`users/${uid}/jars`).get()).size).toBe(6);
    });

    it('returns 403 phone_mismatch when the token belongs to another phone', async () => {
      await verifyPhone(app, PHONE);
      const other = await createPhoneUser('0987654321');
      const res = await request(app).post('/api/v1/users').set(auth(other.idToken)).send(signUpBody);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('phone_mismatch');
    });

    it('returns 403 phone_mismatch for a non-internal (real email) Firebase account', async () => {
      await verifyPhone(app, PHONE);
      const emailUser = await createAuthUser('someone@gmail.com');
      const res = await request(app).post('/api/v1/users').set(auth(emailUser.idToken)).send(signUpBody);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('phone_mismatch');
    });

    it('returns 409 phone_taken if the account number already belongs to someone else', async () => {
      await verifyPhone(app, PHONE);
      await db.doc(`accounts/${PHONE}`).set({ uid: 'someone-else', displayName: 'X' });
      const res = await request(app).post('/api/v1/users').set(auth(token)).send(signUpBody);
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('phone_taken');
    });

    it.each([
      [{ displayName: 'A', phone: '912345678', email: 'a@gmail.com' }],
      [{ displayName: 'A', phone: '1912345678', email: 'a@gmail.com' }],
      [{ displayName: '', phone: PHONE, email: 'a@gmail.com' }],
      [{ displayName: 'A', phone: PHONE }],
      [{ displayName: 'A', phone: PHONE, email: 'not-an-email' }],
      [{ displayName: 'A', phone: PHONE, email: 'a@gmail.com', walletBalance: 999 }],
    ])('returns 422 for invalid body %j', async (body) => {
      const res = await request(app).post('/api/v1/users').set(auth(token)).send(body);
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('validation_error');
    });

    it('returns 422 invalid_json for a malformed body', async () => {
      const res = await request(app)
        .post('/api/v1/users')
        .set(auth(token))
        .set('Content-Type', 'application/json')
        .send('{"displayName":');
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('invalid_json');
    });
  });

  describe('GET /api/v1/users/me', () => {
    it('returns 404 before the profile is created', async () => {
      const res = await request(app).get('/api/v1/users/me').set(auth(token));
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('user_not_found');
    });

    it('returns the profile', async () => {
      await register();
      const res = await request(app).get('/api/v1/users/me').set(auth(token));
      expect(res.status).toBe(200);
      expect(res.body).toMatchObject({ uid, displayName: 'Nguyễn Văn A', accountNo: PHONE, email: 'a@gmail.com' });
    });
  });

  describe('PATCH /api/v1/users/me', () => {
    beforeEach(register);

    it('updates displayName on the user and the account lookup', async () => {
      const res = await request(app)
        .patch('/api/v1/users/me')
        .set(auth(token))
        .send({ displayName: 'Trần Thị B' });
      expect(res.status).toBe(200);
      expect(res.body.displayName).toBe('Trần Thị B');
      expect((await db.doc(`accounts/${PHONE}`).get()).get('displayName')).toBe('Trần Thị B');
    });

    it('sets and clears the avatar', async () => {
      const set = await request(app)
        .patch('/api/v1/users/me')
        .set(auth(token))
        .send({ avatarBase64: 'aGVsbG8=' });
      expect(set.body.avatarBase64).toBe('aGVsbG8=');
      const cleared = await request(app)
        .patch('/api/v1/users/me')
        .set(auth(token))
        .send({ avatarBase64: null });
      expect(cleared.body.avatarBase64).toBeNull();
    });

    it.each([[{}], [{ phone: '0999999999' }], [{ walletBalance: 1 }], [{ displayName: '' }]])(
      'returns 422 for %j',
      async (body) => {
        const res = await request(app).patch('/api/v1/users/me').set(auth(token)).send(body);
        expect(res.status).toBe(422);
      },
    );

    it('returns 404 for a user without profile', async () => {
      const other = await createPhoneUser('0900000001');
      const res = await request(app)
        .patch('/api/v1/users/me')
        .set(auth(other.idToken))
        .send({ displayName: 'C' });
      expect(res.status).toBe(404);
    });
  });

  describe('GET /api/v1/accounts/{accountNo}', () => {
    beforeEach(register);

    it('returns the account owner name', async () => {
      const res = await request(app).get(`/api/v1/accounts/${PHONE}`).set(auth(token));
      expect(res.status).toBe(200);
      expect(res.body).toEqual({ accountNo: PHONE, displayName: 'Nguyễn Văn A' });
    });

    it('returns 404 for an unknown account', async () => {
      const res = await request(app).get('/api/v1/accounts/0900000000').set(auth(token));
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('account_not_found');
    });

    it('returns 422 for a malformed account number', async () => {
      const res = await request(app).get('/api/v1/accounts/abc').set(auth(token));
      expect(res.status).toBe(422);
    });
  });
});
