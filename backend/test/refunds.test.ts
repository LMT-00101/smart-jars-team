import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, instantBank, linkBank, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });
const DAY_MS = 24 * 60 * 60 * 1000;

describe('POST /api/v1/transactions/{id}/refund-request', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let token: string;
  let uid: string;
  let essentials: string;
  let travel: string;

  const post = (path: string, body: object, t = token) =>
    request(app).post(`/api/v1${path}`).set(auth(t)).send(body);
  const refund = (id: string, body: object = {}, t = token) => post(`/transactions/${id}/refund-request`, body, t);
  const notifications = async (u = uid) =>
    (await db.collection(`users/${u}/notifications`).orderBy('createdAt').get()).docs.map((d) => d.data());

  /** Records an expense of 50.000 đ and returns its id. */
  const expense = async () =>
    (await post('/expenses', { jarId: essentials, amount: 50_000, category: 'food' }).expect(201)).body.id as string;

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(new Date('2026-11-21T03:00:00Z'));
    app = createApp({ clock, bankGateway: instantBank() });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    const byName = (n: string) => (jars.body as { id: string; name: string }[]).find((j) => j.name === n)!.id;
    essentials = byName('Thiết yếu');
    travel = byName('Du lịch');
    await setBalances(uid, { wallet: 100_000_000, jars: { [essentials]: 1_000_000, [travel]: 1_000_000 } });
  });

  it('marks an expense refundRequested with reason and time; no money moves; notification', async () => {
    const id = await expense();
    const before = await readBalances(uid);
    clock.advance(DAY_MS);

    const res = await refund(id, { reason: '  Hàng bị lỗi  ' });

    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({
      id,
      type: 'expense',
      status: 'refundRequested',
      refundReason: 'Hàng bị lỗi',
      refundRequestedAt: '2026-11-22T03:00:00.000Z',
    });
    expect(await readBalances(uid)).toEqual(before);
    const stored = await request(app).get(`/api/v1/transactions/${id}`).set(auth(token)).expect(200);
    expect(stored.body.status).toBe('refundRequested');
    expect((await notifications()).at(-1)).toMatchObject({
      title: 'Đã gửi yêu cầu hoàn/hủy',
      body: `Yêu cầu hoàn/hủy giao dịch ${res.body.code} (50.000 đ) đã được ghi nhận.`,
      txId: id,
      read: false,
    });
  });

  it('without a reason (empty body) refundReason is null', async () => {
    const id = await expense();
    const res = await request(app)
      .post(`/api/v1/transactions/${id}/refund-request`)
      .set(auth(token));
    expect(res.status).toBe(200);
    expect(res.body.refundReason).toBeNull();
  });

  it('still counts in the month spending', async () => {
    const id = await expense();
    await refund(id).expect(200);
    const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
    expect(history.body.totalSpent).toBe(50_000);
  });

  it('p2pOut: the recipient transaction stays success', async () => {
    const other = await registerUser(app, '0987654321');
    const sent = await post('/transfers', {
      from: { kind: 'wallet' },
      to: { kind: 'user', accountNo: '0987654321' },
      amount: 100_000,
    }).expect(201);

    await refund(sent.body.id).expect(200);
    const theirs = await db.collection(`users/${other.uid}/transactions`).get();
    expect(theirs.docs.map((d) => d.get('status'))).toEqual(['success']);
    expect((await readBalances(other.uid)).wallet).toBe(100_000);
  });

  it('bankTransfer and phoneTopup can be refunded', async () => {
    const bank = await post('/transfers', {
      from: { kind: 'wallet' },
      to: { kind: 'bank', bankBin: '970418', bankShortName: 'BIDV', accountNumber: '1234567890', holderName: 'A' },
      amount: 100_000,
    }).expect(201);
    clock.advance(6_000);
    const phone = await post('/phone-topups', {
      phone: '0987654321',
      amount: 50_000,
      from: { kind: 'wallet' },
    }).expect(201);

    expect((await refund(bank.body.id)).status).toBe(200);
    expect((await refund(phone.body.id)).status).toBe(200);
  });

  it('409 refund_already_requested the second time', async () => {
    const id = await expense();
    await refund(id).expect(200);
    const res = await refund(id);
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('refund_already_requested');
  });

  it('two concurrent requests for the same transaction: one 200, one 409', async () => {
    const id = await expense();
    const results = await Promise.all([refund(id, { reason: 'A' }), refund(id, { reason: 'B' })]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
    expect(results.find((r) => r.status === 409)?.body.error).toBe('refund_already_requested');
    const refundNotes = (await notifications()).filter((n) => n.title === 'Đã gửi yêu cầu hoàn/hủy');
    expect(refundNotes).toHaveLength(1);
  });

  it('400 not_refundable for own moves, incoming money and failed transactions', async () => {
    const bankId = await linkBank(app, token);
    const topup = await post('/topups', { linkedBankId: bankId, to: { kind: 'wallet' }, amount: 10_000 }).expect(201);
    const withdraw = await post('/withdrawals', { from: { kind: 'wallet' }, linkedBankId: bankId, amount: 10_000 }).expect(
      201,
    );
    const jarTransfer = await post('/jars/transfers', {
      from: { kind: 'wallet' },
      to: { kind: 'jar', id: essentials },
      amount: 10_000,
    }).expect(201);
    const failed = await post('/transfers', {
      from: { kind: 'wallet' },
      to: { kind: 'bank', bankBin: '970418', bankShortName: 'BIDV', accountNumber: '1234567890', holderName: 'A' },
      amount: 60_000_000,
    }).expect(201);
    expect(failed.body.status).toBe('failed');

    // Incoming p2p on the recipient side.
    const other = await registerUser(app, '0987654321');
    await setBalances(other.uid, { wallet: 50_000 });
    await request(app)
      .post('/api/v1/transfers')
      .set(auth(other.idToken))
      .send({ from: { kind: 'wallet' }, to: { kind: 'user', accountNo: '0912345678' }, amount: 20_000 })
      .expect(201);
    const incoming = (await db.collection(`users/${uid}/transactions`).where('type', '==', 'p2pIn').get()).docs[0]!.id;

    for (const id of [topup.body.id, withdraw.body.id, jarTransfer.body.id, failed.body.id, incoming]) {
      const res = await refund(id);
      expect(res.status, id).toBe(400);
      expect(res.body.error).toBe('not_refundable');
    }
  });

  it('within 30 days only', async () => {
    const first = await expense();
    const second = await expense();
    clock.advance(30 * DAY_MS);
    expect((await refund(first)).status).toBe(200);

    clock.advance(1);
    const res = await refund(second);
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('refund_window_expired');
  });

  it("404 for an unknown id or someone else's transaction", async () => {
    const id = await expense();
    expect((await refund('nope')).status).toBe(404);
    const other = await registerUser(app, '0987654321');
    const res = await refund(id, {}, other.idToken);
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('transaction_not_found');
  });

  it('422 for a reason above 200 characters or extra fields', async () => {
    const id = await expense();
    expect((await refund(id, { reason: 'x'.repeat(201) })).status).toBe(422);
    expect((await refund(id, { reason: 'ok', amount: 1 })).status).toBe(422);
  });

  it('401 without a token', async () => {
    expect((await request(app).post('/api/v1/transactions/x/refund-request').send({})).status).toBe(401);
  });
});
