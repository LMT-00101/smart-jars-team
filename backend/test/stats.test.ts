import { Timestamp } from 'firebase-admin/firestore';
import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, registerUser, resetEmulators } from './helpers';

const PHONE = '0912345678';
const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

interface Seed {
  type: string;
  amount: number;
  at: string;
  status?: string;
  source?: { kind: string; id: string | null; label: string };
  target?: { kind: string; id: string | null; label: string };
}

describe('statistics API', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let ids: Record<string, string>;

  const jar = (name: string) => ({ kind: 'jar', id: ids[name]!, label: name });
  const wallet = { kind: 'wallet', id: null, label: 'Ví' };
  const card = { kind: 'bank', id: 'b1', label: 'Vietcombank ••1234' };
  const seed = async (rows: Seed[]) => {
    for (const r of rows) {
      await db.collection(`users/${uid}/transactions`).add({
        code: 'SJTEST',
        type: r.type,
        title: r.type,
        amount: r.amount,
        direction: 'out',
        status: r.status ?? 'success',
        createdAt: Timestamp.fromDate(new Date(r.at)),
        source: r.source ?? wallet,
        target: r.target ?? { kind: 'merchant', id: null, label: 'Shop' },
      });
    }
  };
  const monthly = (q = '') => request(app).get(`/api/v1/stats/monthly${q}`).set(auth(token));
  const byJar = (q = '') => request(app).get(`/api/v1/stats/by-jar${q}`).set(auth(token));

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(NOW) });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    ids = Object.fromEntries((jars.body as { id: string; name: string }[]).map((j) => [j.name, j.id]));
  });

  // November 2026 (now = 21/11): income 5.000.000 + 300.000 (p2pIn) = 5.300.000; failed top-up ignored.
  // Spending: 500.000 + 250.000 (jars) + 400.000 (wallet transfer) + 100.000 (card) + 50.000 (phone top-up,
  // refundRequested still counts) = 1.300.000. Withdraw, jarTransfer and failed spending are not spending.
  const november = (): Seed[] => [
    { type: 'topup', amount: 5_000_000, at: '2026-11-02T03:00:00Z' },
    { type: 'p2pIn', amount: 300_000, at: '2026-11-03T03:00:00Z' },
    { type: 'topup', amount: 9_000_000, at: '2026-11-04T03:00:00Z', status: 'failed' },
    { type: 'expense', amount: 500_000, at: '2026-11-05T03:00:00Z', source: jar('Thiết yếu') },
    { type: 'expense', amount: 250_000, at: '2026-11-06T03:00:00Z', source: jar('Mua sắm') },
    { type: 'p2pOut', amount: 400_000, at: '2026-11-07T03:00:00Z', source: wallet },
    { type: 'bankTransfer', amount: 100_000, at: '2026-11-08T03:00:00Z', source: card },
    { type: 'phoneTopup', amount: 50_000, at: '2026-11-09T03:00:00Z', status: 'refundRequested', source: jar('Thiết yếu') },
    { type: 'expense', amount: 700_000, at: '2026-11-10T03:00:00Z', status: 'failed', source: jar('Thiết yếu') },
    { type: 'withdraw', amount: 800_000, at: '2026-11-11T03:00:00Z' },
    { type: 'jarTransfer', amount: 600_000, at: '2026-11-12T03:00:00Z', source: wallet, target: jar('Thiết yếu') },
  ];

  it('monthly: income = topup + p2pIn, expense = Tổng chi, equal to the history total and by-jar total', async () => {
    await seed(november());
    const history = await request(app).get('/api/v1/transactions?month=2026-11').set(auth(token)).expect(200);
    const m = await monthly('?months=1').expect(200);
    const b = await byJar('?month=2026-11').expect(200);

    expect(m.body.months).toEqual([{ month: '2026-11', income: 5_300_000, expense: 1_300_000 }]);
    expect(history.body.totalSpent).toBe(1_300_000);
    expect(b.body.total).toBe(1_300_000);
    expect(m.body.months[0].expense).toBe(history.body.totalSpent);
    expect(b.body.total).toBe(history.body.totalSpent);
    expect(b.body.items.reduce((s: number, i: { amount: number }) => s + i.amount, 0)).toBe(1_300_000);
  });

  it('monthly: N months, oldest first, empty months are 0, and months are cut at Vietnamese midnight', async () => {
    await seed([
      { type: 'expense', amount: 100_000, at: '2026-09-15T03:00:00Z', source: jar('Thiết yếu') },
      { type: 'topup', amount: 1_000_000, at: '2026-10-31T16:59:59Z' }, // 23:59:59 on 31/10 in Vietnam
      { type: 'topup', amount: 2_000_000, at: '2026-10-31T17:00:00Z' }, // 00:00 on 1/11 in Vietnam
      { type: 'expense', amount: 10_000, at: '2026-06-01T03:00:00Z', source: jar('Thiết yếu') }, // out of range
    ]);
    const res = await monthly('?months=3').expect(200);
    expect(res.body.months).toEqual([
      { month: '2026-09', income: 0, expense: 100_000 },
      { month: '2026-10', income: 1_000_000, expense: 0 },
      { month: '2026-11', income: 2_000_000, expense: 0 },
    ]);
  });

  it('monthly: default is 6 months, crossing the year boundary; 12 is the maximum', async () => {
    const six = await monthly().expect(200);
    expect(six.body.months.map((x: { month: string }) => x.month)).toEqual([
      '2026-06', '2026-07', '2026-08', '2026-09', '2026-10', '2026-11',
    ]);
    const twelve = await monthly('?months=12').expect(200);
    expect(twelve.body.months).toHaveLength(12);
    expect(twelve.body.months[0].month).toBe('2025-12');
    expect(twelve.body.months.every((x: { income: number; expense: number }) => x.income === 0 && x.expense === 0)).toBe(true);
  });

  it('monthly: months 0, 13, 1.5 or abc → 422; unknown query key → 422', async () => {
    for (const q of ['?months=0', '?months=13', '?months=1.5', '?months=abc', '?foo=1']) {
      const res = await monthly(q);
      expect(res.status, q).toBe(422);
    }
  });

  it('by-jar: grouped by source, biggest first, percentages, wallet and card kept apart from jars', async () => {
    await seed(november());
    const res = await byJar('?month=2026-11').expect(200);
    expect(res.body.month).toBe('2026-11');
    expect(res.body.items).toEqual([
      expect.objectContaining({ kind: 'jar', id: ids['Thiết yếu'], label: 'Thiết yếu', amount: 550_000, percent: 42.3 }),
      expect.objectContaining({ kind: 'wallet', id: null, amount: 400_000, percent: 30.8, color: null }),
      expect.objectContaining({ kind: 'jar', id: ids['Mua sắm'], label: 'Mua sắm', amount: 250_000, percent: 19.2 }),
      expect.objectContaining({ kind: 'card', id: null, amount: 100_000, percent: 7.7, color: null }),
    ]);
    expect(res.body.items[0].color).toMatch(/^#/);
  });

  it('by-jar: defaults to the current month; an empty month has total 0 and no items', async () => {
    await seed([{ type: 'expense', amount: 80_000, at: '2026-11-05T03:00:00Z', source: jar('Học tập') }]);
    const cur = await byJar().expect(200);
    expect(cur.body).toMatchObject({ month: '2026-11', total: 80_000 });
    expect(cur.body.items[0].percent).toBe(100);
    const other = await byJar('?month=2026-03').expect(200);
    expect(other.body).toEqual({ month: '2026-03', total: 0, items: [] });
  });

  it('by-jar: a deleted jar keeps the label saved on its transactions; a renamed jar shows its new name', async () => {
    await seed([
      { type: 'expense', amount: 30_000, at: '2026-11-05T03:00:00Z', source: jar('Học tập') },
      { type: 'expense', amount: 20_000, at: '2026-11-06T03:00:00Z', source: jar('Mua sắm') },
    ]);
    await request(app).patch(`/api/v1/jars/${ids['Mua sắm']}`).set(auth(token)).send({ name: 'Sắm sửa' }).expect(200);
    await request(app).delete(`/api/v1/jars/${ids['Học tập']}`).set(auth(token)).expect(204);
    const res = await byJar('?month=2026-11').expect(200);
    expect(res.body.items.map((i: { label: string; color: string | null }) => [i.label, i.color === null])).toEqual([
      ['Học tập', true],
      ['Sắm sửa', false],
    ]);
    expect(res.body.total).toBe(50_000);
  });

  it('by-jar: a bad month → 422', async () => {
    expect((await byJar('?month=2026-13')).status).toBe(422);
    expect((await byJar('?month=nov')).status).toBe(422);
  });

  it('401 without a token', async () => {
    expect((await request(app).get('/api/v1/stats/monthly')).status).toBe(401);
    expect((await request(app).get('/api/v1/stats/by-jar')).status).toBe(401);
  });

  it('real flows: spending made through the API shows up in all three views', async () => {
    await db.doc(`users/${uid}/jars/${ids['Thiết yếu']}`).update({ balance: 2_000_000 });
    await request(app)
      .post('/api/v1/expenses')
      .set(auth(token))
      .send({ jarId: ids['Thiết yếu'], amount: 123_000, category: 'food' })
      .expect(201);
    const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
    const m = await monthly('?months=1').expect(200);
    const b = await byJar().expect(200);
    expect(history.body.totalSpent).toBe(123_000);
    expect(m.body.months[0].expense).toBe(123_000);
    expect(b.body.total).toBe(123_000);
  });
});
