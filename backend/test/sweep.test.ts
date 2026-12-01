import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/jars/sweep', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let ids: Record<string, string>;

  const sweep = (body: unknown, t = token) => request(app).post('/api/v1/jars/sweep').set(auth(t)).send(body);
  const count = async (sub: string) => (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;
  const totalSpent = async () =>
    (await request(app).get('/api/v1/transactions?month=2026-11').set(auth(token)).expect(200)).body.totalSpent;

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(NOW) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    ids = Object.fromEntries((jars.body as { id: string; name: string }[]).map((j) => [j.name, j.id]));
  });

  it('moves every selected jar to the wallet: balances, one jarTransfer per jar, one summary notification', async () => {
    await setBalances(uid, {
      wallet: 1_000_000,
      jars: { [ids['Thiết yếu']!]: 500_000, [ids['Du lịch']!]: 250_001, [ids['Mua sắm']!]: 100_000 },
    });
    const res = await sweep({ jarIds: [ids['Thiết yếu'], ids['Du lịch'], ids['Mua sắm']] }).expect(201);

    expect(res.body.total).toBe(850_001);
    expect(res.body.items).toEqual([
      { jarId: ids['Thiết yếu'], jarName: 'Thiết yếu', amount: 500_000 },
      { jarId: ids['Du lịch'], jarName: 'Du lịch', amount: 250_001 },
      { jarId: ids['Mua sắm'], jarName: 'Mua sắm', amount: 100_000 },
    ]);
    expect(res.body.transactions).toHaveLength(3);
    expect(res.body.transactions[0]).toMatchObject({
      type: 'jarTransfer',
      direction: 'internal',
      status: 'success',
      note: 'Gom tiền về Ví',
      amount: 500_000,
      source: { kind: 'jar', id: ids['Thiết yếu'], label: 'Thiết yếu' },
      target: { kind: 'wallet', id: null, label: 'Ví' },
    });

    const b = await readBalances(uid);
    expect(b.wallet).toBe(1_000_000 + 850_001);
    for (const name of ['Thiết yếu', 'Du lịch', 'Mua sắm']) expect(b.jars[ids[name]!]).toBe(0);

    expect(await count('transactions')).toBe(3);
    const notes = await db.collection(`users/${uid}/notifications`).get();
    expect(notes.size).toBe(1);
    expect(notes.docs[0]!.data()).toMatchObject({
      title: 'Đã gom tiền về Ví',
      body: 'Đã gom 850.001 đ từ 3 hũ về Ví.',
      read: false,
      txId: null,
    });
  });

  it('skips jars with a balance of 0 (no transaction for them, they are not counted)', async () => {
    await setBalances(uid, { wallet: 0, jars: { [ids['Học tập']!]: 300_000 } });
    const res = await sweep({ jarIds: [ids['Thiết yếu'], ids['Học tập'], ids['Đầu tư']] }).expect(201);
    expect(res.body.total).toBe(300_000);
    expect(res.body.items).toHaveLength(1);
    expect(await count('transactions')).toBe(1);
    const notes = await db.collection(`users/${uid}/notifications`).get();
    expect(notes.docs[0]!.data().body).toBe('Đã gom 300.000 đ từ 1 hũ về Ví.');
    expect((await readBalances(uid)).wallet).toBe(300_000);
  });

  it('a jar that is not yours (unknown, or another user) → 404 and nothing changes', async () => {
    await setBalances(uid, { wallet: 10_000, jars: { [ids['Thiết yếu']!]: 500_000 } });
    const other = await registerUser(app, '0987654321');
    const otherJars = await request(app).get('/api/v1/jars').set(auth(other.idToken)).expect(200);
    for (const strange of ['no-such-jar', otherJars.body[0].id as string]) {
      const res = await sweep({ jarIds: [ids['Thiết yếu'], strange] });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('jar_not_found');
    }
    const b = await readBalances(uid);
    expect(b.wallet).toBe(10_000);
    expect(b.jars[ids['Thiết yếu']!]).toBe(500_000);
    expect(await count('transactions')).toBe(0);
    expect(await count('notifications')).toBe(0);
  });

  it('every selected jar is empty → 400 nothing_to_sweep, nothing written', async () => {
    const res = await sweep({ jarIds: [ids['Thiết yếu'], ids['Du lịch']] });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('nothing_to_sweep');
    expect(await count('transactions')).toBe(0);
    expect(await count('notifications')).toBe(0);
  });

  it('does not change "Tổng chi" or the plan counter of a spending jar', async () => {
    await setBalances(uid, { wallet: 0, jars: { [ids['Thiết yếu']!]: 2_000_000 } });
    await request(app)
      .put('/api/v1/plan')
      .set(auth(token))
      .send({ income: 10_000_000, percents: { [ids['Thiết yếu']!]: 55, [ids['Khẩn cấp']!]: 45 } })
      .expect(200);
    await request(app)
      .post('/api/v1/expenses')
      .set(auth(token))
      .send({ jarId: ids['Thiết yếu'], amount: 400_000, category: 'food' })
      .expect(201);
    const used = async () =>
      (await request(app).get('/api/v1/plan/progress').set(auth(token)).expect(200)).body.items.find(
        (i: { jarName: string }) => i.jarName === 'Thiết yếu',
      ).used;
    expect(await totalSpent()).toBe(400_000);
    expect(await used()).toBe(400_000);

    await sweep({ jarIds: [ids['Thiết yếu']] }).expect(201);

    expect(await totalSpent()).toBe(400_000);
    expect(await used()).toBe(400_000);
    const types = (await db.collection(`users/${uid}/notifications`).get()).docs.map((d) => d.data().type);
    expect(types.filter((t) => t === 'budgetWarning' || t === 'budgetExceeded')).toHaveLength(0);
  });

  it('validation: empty, repeated, 21 ids, bad id, extra field, wrong type → 422', async () => {
    const id = ids['Thiết yếu'];
    const tooMany = Array.from({ length: 21 }, (_, i) => `jar${i}`);
    for (const body of [
      { jarIds: [] },
      { jarIds: [id, id] },
      { jarIds: tooMany },
      { jarIds: ['bad id!'] },
      { jarIds: [id], extra: 1 },
      { jarIds: id },
      {},
    ]) {
      const res = await sweep(body);
      expect(res.status, JSON.stringify(body)).toBe(422);
    }
  });

  it('401 without a token', async () => {
    expect((await request(app).post('/api/v1/jars/sweep').send({ jarIds: ['a'] })).status).toBe(401);
  });
});
