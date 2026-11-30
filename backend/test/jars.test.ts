import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, registerUser, resetEmulators, setBalances } from './helpers';

const PHONE = '0912345678';
const OTHER_PHONE = '0987654321';
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('jars', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;

  const jarIdByName = async (name: string): Promise<string> => {
    const res = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    const jar = (res.body as { id: string; name: string }[]).find((j) => j.name === name);
    if (!jar) throw new Error(`no jar ${name}`);
    return jar.id;
  };

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock() });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
  });

  describe('GET /api/v1/jars', () => {
    it('lists the 6 default jars in order', async () => {
      const res = await request(app).get('/api/v1/jars').set(auth(token));
      expect(res.status).toBe(200);
      expect(res.body.map((j: { name: string }) => j.name)).toEqual([
        'Thiết yếu',
        'Khẩn cấp',
        'Du lịch',
        'Mua sắm',
        'Học tập',
        'Đầu tư',
      ]);
      expect(res.body[1]).toMatchObject({
        icon: 'emergency',
        color: '#C62828',
        balance: 0,
        isSavings: true,
        order: 1,
      });
      expect(typeof res.body[0].id).toBe('string');
      expect(Date.parse(res.body[0].createdAt)).not.toBeNaN();
    });

    it('needs a token', async () => {
      const res = await request(app).get('/api/v1/jars');
      expect(res.status).toBe(401);
    });

    it('does not show jars of another user', async () => {
      const other = await registerUser(app, OTHER_PHONE);
      await request(app)
        .post('/api/v1/jars')
        .set(auth(other.idToken))
        .send({ name: 'Riêng tư', icon: 'gift', color: '#123456' })
        .expect(201);
      const res = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
      expect(res.body).toHaveLength(6);
    });

    it('404 user_not_found without a profile', async () => {
      await db.recursiveDelete(db.doc(`users/${uid}`));
      const res = await request(app).get('/api/v1/jars').set(auth(token));
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('user_not_found');
    });
  });

  describe('POST /api/v1/jars', () => {
    it('creates an empty jar at the end', async () => {
      const res = await request(app)
        .post('/api/v1/jars')
        .set(auth(token))
        .send({ name: '  Quà tặng ', icon: 'gift', color: '#ff8800', isSavings: true });
      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({
        name: 'Quà tặng',
        icon: 'gift',
        color: '#FF8800',
        balance: 0,
        isSavings: true,
        order: 6,
      });
      const stored = await db.doc(`users/${uid}/jars/${res.body.id}`).get();
      expect(stored.get('name')).toBe('Quà tặng');

      const list = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
      expect(list.body).toHaveLength(7);
      expect(list.body[6].id).toBe(res.body.id);
    });

    it('isSavings defaults to false', async () => {
      const res = await request(app)
        .post('/api/v1/jars')
        .set(auth(token))
        .send({ name: 'Nhà cửa', icon: 'home', color: '#00AA00' })
        .expect(201);
      expect(res.body.isSavings).toBe(false);
    });

    it('409 jar_name_taken for a duplicate name (case-insensitive)', async () => {
      const res = await request(app)
        .post('/api/v1/jars')
        .set(auth(token))
        .send({ name: 'du lịch', icon: 'travel', color: '#00AA00' });
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('jar_name_taken');
    });

    it.each([
      [{ name: '', icon: 'gift', color: '#000000' }],
      [{ name: 'X', icon: 'rocket', color: '#000000' }],
      [{ name: 'X', icon: 'gift', color: 'red' }],
      [{ name: 'X', icon: 'gift', color: '#000000', balance: 1000 }],
      [{ name: 'X'.repeat(31), icon: 'gift', color: '#000000' }],
    ])('422 for invalid body %j', async (body) => {
      const res = await request(app).post('/api/v1/jars').set(auth(token)).send(body);
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('validation_error');
    });
  });

  describe('PATCH /api/v1/jars/:id', () => {
    it('updates name, color, icon and isSavings', async () => {
      const id = await jarIdByName('Mua sắm');
      const res = await request(app)
        .patch(`/api/v1/jars/${id}`)
        .set(auth(token))
        .send({ name: 'Sắm Tết', color: '#abcdef', icon: 'gift', isSavings: true });
      expect(res.status).toBe(200);
      expect(res.body).toMatchObject({
        id,
        name: 'Sắm Tết',
        color: '#ABCDEF',
        icon: 'gift',
        isSavings: true,
        balance: 0,
        order: 3,
      });
    });

    it('keeps its own name without conflict', async () => {
      const id = await jarIdByName('Mua sắm');
      await request(app).patch(`/api/v1/jars/${id}`).set(auth(token)).send({ name: 'mua sắm' }).expect(200);
    });

    it('409 when renaming to another jar name', async () => {
      const id = await jarIdByName('Mua sắm');
      const res = await request(app).patch(`/api/v1/jars/${id}`).set(auth(token)).send({ name: 'Du lịch' });
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('jar_name_taken');
    });

    it('422 for an empty body', async () => {
      const id = await jarIdByName('Mua sắm');
      const res = await request(app).patch(`/api/v1/jars/${id}`).set(auth(token)).send({});
      expect(res.status).toBe(422);
    });

    it('404 jar_not_found', async () => {
      const res = await request(app).patch('/api/v1/jars/nope').set(auth(token)).send({ name: 'A' });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('jar_not_found');
    });
  });

  describe('DELETE /api/v1/jars/:id', () => {
    it('deletes an empty jar', async () => {
      const id = await jarIdByName('Học tập');
      await request(app).delete(`/api/v1/jars/${id}`).set(auth(token)).expect(204);
      expect((await db.doc(`users/${uid}/jars/${id}`).get()).exists).toBe(false);
    });

    it('409 jar_not_empty when the jar still has money', async () => {
      const id = await jarIdByName('Học tập');
      await setBalances(uid, { jars: { [id]: 10_000 } });
      const res = await request(app).delete(`/api/v1/jars/${id}`).set(auth(token));
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('jar_not_empty');
      expect((await db.doc(`users/${uid}/jars/${id}`).get()).get('balance')).toBe(10_000);
    });

    it('404 for an unknown jar or a jar of another user', async () => {
      await request(app).delete('/api/v1/jars/nope').set(auth(token)).expect(404);
      const other = await registerUser(app, OTHER_PHONE);
      const id = await jarIdByName('Học tập');
      await request(app).delete(`/api/v1/jars/${id}`).set(auth(other.idToken)).expect(404);
    });
  });
});
