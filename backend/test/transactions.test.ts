import { Timestamp } from 'firebase-admin/firestore';
import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { currentMonth } from '../src/services/transaction_query_service';
import { fakeClock, registerUser, resetEmulators } from './helpers';

const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

/** Writes a transaction straight into the emulator (test setup only). */
async function addTx(uid: string, createdAt: string, fields: Record<string, unknown>): Promise<string> {
  const ref = db.collection(`users/${uid}/transactions`).doc();
  await ref.set({
    code: 'SJ261121ABCDEF',
    title: 'Giao dịch thử',
    direction: 'out',
    status: 'success',
    source: { kind: 'wallet', id: null, label: 'Ví' },
    target: { kind: 'merchant', id: null, label: 'Khác' },
    category: null,
    note: null,
    receiptId: null,
    ...fields,
    createdAt: Timestamp.fromDate(new Date(createdAt)),
  });
  return ref.id;
}

describe('currentMonth', () => {
  it('uses the Vietnam date (UTC+7)', () => {
    expect(currentMonth(new Date('2026-10-31T16:59:59Z'))).toBe('2026-10');
    expect(currentMonth(new Date('2026-10-31T17:00:00Z'))).toBe('2026-11');
    expect(currentMonth(new Date('2026-12-31T17:00:00Z'))).toBe('2027-01');
  });
});

describe('/api/v1/transactions', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let ids: Record<string, string>;

  const list = (query = '', t = token) => request(app).get(`/api/v1/transactions${query}`).set(auth(t));

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(NOW) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    ids = {
      // November 2026 (Vietnam time)
      firstMinuteNov: await addTx(uid, '2026-10-31T17:00:00Z', { type: 'expense', amount: 100_000 }),
      p2pOut: await addTx(uid, '2026-11-10T05:00:00Z', { type: 'p2pOut', amount: 50_000 }),
      withdraw: await addTx(uid, '2026-11-11T05:00:00Z', { type: 'withdraw', amount: 70_000 }),
      jarTransfer: await addTx(uid, '2026-11-12T05:00:00Z', { type: 'jarTransfer', amount: 30_000, direction: 'internal' }),
      failed: await addTx(uid, '2026-11-13T05:00:00Z', { type: 'expense', amount: 999_000, status: 'failed' }),
      topup: await addTx(uid, '2026-11-20T05:00:00Z', { type: 'topup', amount: 1_000_000, direction: 'in' }),
      // October 2026: last second in Vietnam
      lastSecondOct: await addTx(uid, '2026-10-31T16:59:59Z', { type: 'expense', amount: 200_000 }),
    };
  });

  it('lists the current month, newest first, with total spent vs last month', async () => {
    const res = await list();
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({
      month: '2026-11',
      // expense 100.000 + p2pOut 50.000; withdraw, jar transfer, failed and top-up do not count.
      totalSpent: 150_000,
      previousMonth: '2026-10',
      previousTotalSpent: 200_000,
      changePercent: -25,
    });
    expect(res.body.items.map((t: { id: string }) => t.id)).toEqual([
      ids.topup,
      ids.failed,
      ids.jarTransfer,
      ids.withdraw,
      ids.p2pOut,
      ids.firstMinuteNov,
    ]);
  });

  it('?month= picks another month; changePercent null when the previous month had no spending', async () => {
    const res = await list('?month=2026-10');
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({
      month: '2026-10',
      totalSpent: 200_000,
      previousMonth: '2026-09',
      previousTotalSpent: 0,
      changePercent: null,
    });
    expect(res.body.items.map((t: { id: string }) => t.id)).toEqual([ids.lastSecondOct]);
  });

  it('January compares with December of the previous year; empty month', async () => {
    const res = await list('?month=2027-01');
    expect(res.body).toMatchObject({ month: '2027-01', previousMonth: '2026-12', totalSpent: 0, items: [] });
  });

  it('rounds changePercent to 1 decimal', async () => {
    await addTx(uid, '2026-11-15T05:00:00Z', { type: 'expense', amount: 1_000 });
    // 151.000 vs 200.000 → -24.5 %
    expect((await list()).body.changePercent).toBe(-24.5);
  });

  it('includes transactions made through the API', async () => {
    const jars = await request(app).get('/api/v1/jars').set(auth(token));
    const jarId = (jars.body as { id: string }[])[0]!.id;
    await db.doc(`users/${uid}/jars/${jarId}`).update({ balance: 40_000 });
    const spent = await request(app)
      .post('/api/v1/expenses')
      .set(auth(token))
      .send({ jarId, amount: 40_000, category: 'food' })
      .expect(201);
    const res = await list();
    expect(res.body.totalSpent).toBe(190_000);
    expect(res.body.items[0]).toEqual(spent.body);
  });

  it.each(['2026-13', '2026-1', 'abc', '2026-11-01'])('422 for month=%s', async (month) => {
    const res = await list(`?month=${month}`);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it('GET /transactions/{id} returns one transaction', async () => {
    const res = await request(app).get(`/api/v1/transactions/${ids.p2pOut}`).set(auth(token));
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: ids.p2pOut, type: 'p2pOut', amount: 50_000, failureReason: null });
  });

  it('404 transaction_not_found', async () => {
    const res = await request(app).get('/api/v1/transactions/doesNotExist1').set(auth(token));
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('transaction_not_found');
  });

  it('another user does not see my transactions', async () => {
    const other = await registerUser(app, '0987654321');
    const res = await list('', other.idToken);
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ totalSpent: 0, previousTotalSpent: 0, items: [] });
    const one = await request(app).get(`/api/v1/transactions/${ids.p2pOut}`).set(auth(other.idToken));
    expect(one.status).toBe(404);
  });

  it('401 without a token', async () => {
    await request(app).get('/api/v1/transactions').expect(401);
  });
});
