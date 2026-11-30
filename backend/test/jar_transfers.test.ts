import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { TX_CODE_PATTERN } from '../src/services/tx_code';
import { fakeClock, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const PHONE = '0912345678';
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/jars/transfers', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let essentials: string;
  let travel: string;

  const transfer = (body: object) =>
    request(app).post('/api/v1/jars/transfers').set(auth(token)).send(body);
  const countDocs = async (sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')) });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    const byName = (n: string) => (jars.body as { id: string; name: string }[]).find((j) => j.name === n)!.id;
    essentials = byName('Thiết yếu');
    travel = byName('Du lịch');
  });

  it('wallet → jar with enough money: moves the amount, writes transaction + notification', async () => {
    await setBalances(uid, { wallet: 500_000 });
    const res = await transfer({
      from: { kind: 'wallet' },
      to: { kind: 'jar', id: travel },
      amount: 200_000,
      note: '  Đi Đà Lạt ',
    });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'jarTransfer',
      title: 'Chuyển từ Ví sang hũ Du lịch',
      amount: 200_000,
      direction: 'internal',
      status: 'success',
      source: { kind: 'wallet', id: null, label: 'Ví' },
      target: { kind: 'jar', id: travel, label: 'Du lịch' },
      category: null,
      note: 'Đi Đà Lạt',
      receiptId: null,
      createdAt: '2026-11-21T03:00:00.000Z',
    });
    expect(res.body.code).toMatch(TX_CODE_PATTERN);
    expect(res.body.code.slice(0, 8)).toBe('SJ261121');

    const balances = await readBalances(uid);
    expect(balances.wallet).toBe(300_000);
    expect(balances.jars[travel]).toBe(200_000);

    const tx = await db.doc(`users/${uid}/transactions/${res.body.id}`).get();
    expect(tx.get('code')).toBe(res.body.code);
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.size).toBe(1);
    expect(notifications.docs[0]?.data()).toMatchObject({
      title: 'Chuyển hũ thành công',
      body: 'Đã chuyển 200.000 đ từ Ví sang hũ Du lịch.',
      read: false,
      txId: res.body.id,
    });
  });

  it('jar → jar and jar → wallet', async () => {
    await setBalances(uid, { jars: { [essentials]: 100_000 } });
    await transfer({ from: { kind: 'jar', id: essentials }, to: { kind: 'jar', id: travel }, amount: 60_000 })
      .expect(201);
    const back = await transfer({ from: { kind: 'jar', id: travel }, to: { kind: 'wallet' }, amount: 60_000 });
    expect(back.status).toBe(201);
    expect(back.body.title).toBe('Chuyển từ hũ Du lịch sang Ví');

    const balances = await readBalances(uid);
    expect(balances).toMatchObject({ wallet: 60_000 });
    expect(balances.jars[essentials]).toBe(40_000);
    expect(balances.jars[travel]).toBe(0);
    expect(await countDocs('transactions')).toBe(2);
  });

  it('can move the whole balance', async () => {
    await setBalances(uid, { wallet: 70_000 });
    await transfer({ from: { kind: 'wallet' }, to: { kind: 'jar', id: travel }, amount: 70_000 }).expect(201);
    expect((await readBalances(uid)).wallet).toBe(0);
  });

  it('400 insufficient_balance and changes nothing', async () => {
    await setBalances(uid, { wallet: 50_000 });
    const res = await transfer({ from: { kind: 'wallet' }, to: { kind: 'jar', id: travel }, amount: 50_001 });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('insufficient_balance');

    const balances = await readBalances(uid);
    expect(balances.wallet).toBe(50_000);
    expect(balances.jars[travel]).toBe(0);
    expect(await countDocs('transactions')).toBe(0);
    expect(await countDocs('notifications')).toBe(0);
  });

  it('two concurrent transfers never make the balance negative', async () => {
    await setBalances(uid, { jars: { [essentials]: 100_000 } });
    const body = { from: { kind: 'jar', id: essentials }, to: { kind: 'jar', id: travel }, amount: 70_000 };
    const results = await Promise.all([transfer(body), transfer(body)]);

    expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
    expect(results.find((r) => r.status === 400)?.body.error).toBe('insufficient_balance');
    const balances = await readBalances(uid);
    expect(balances.jars[essentials]).toBe(30_000);
    expect(balances.jars[travel]).toBe(70_000);
    expect(await countDocs('transactions')).toBe(1);
  });

  it('400 same_source_target', async () => {
    await setBalances(uid, { wallet: 100_000 });
    const wallet = await transfer({ from: { kind: 'wallet' }, to: { kind: 'wallet' }, amount: 1000 });
    expect(wallet.status).toBe(400);
    expect(wallet.body.error).toBe('same_source_target');
    const jar = await transfer({ from: { kind: 'jar', id: travel }, to: { kind: 'jar', id: travel }, amount: 1000 });
    expect(jar.body.error).toBe('same_source_target');
  });

  it('404 jar_not_found for an unknown jar', async () => {
    await setBalances(uid, { wallet: 100_000 });
    const res = await transfer({ from: { kind: 'wallet' }, to: { kind: 'jar', id: 'missing' }, amount: 1000 });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('jar_not_found');
    expect((await readBalances(uid)).wallet).toBe(100_000);
  });

  it.each([0, -1000, 1000.5, '1000', null])('422 for amount %j', async (amount) => {
    const res = await transfer({ from: { kind: 'wallet' }, to: { kind: 'jar', id: travel }, amount });
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it.each([
    [{ from: { kind: 'bank' }, to: { kind: 'wallet' }, amount: 1000 }],
    [{ from: { kind: 'jar' }, to: { kind: 'wallet' }, amount: 1000 }],
    [{ from: { kind: 'jar', id: 'a/b' }, to: { kind: 'wallet' }, amount: 1000 }],
    [{ from: { kind: 'wallet' }, amount: 1000 }],
  ])('422 for invalid endpoints %j', async (body) => {
    const res = await transfer(body);
    expect(res.status).toBe(422);
  });

  it('401 without a token', async () => {
    await request(app).post('/api/v1/jars/transfers').send({}).expect(401);
  });
});
