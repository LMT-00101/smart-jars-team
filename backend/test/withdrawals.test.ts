import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, instantBank, linkBank, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/withdrawals', () => {
  let app: ReturnType<typeof createApp>;
  let bank: ReturnType<typeof instantBank>;
  let token: string;
  let uid: string;
  let bankId: string;
  let travel: string; // savings jar
  let essentials: string; // not a savings jar

  const withdraw = (body: object) => request(app).post('/api/v1/withdrawals').set(auth(token)).send(body);
  const countDocs = async (sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  beforeEach(async () => {
    await resetEmulators();
    bank = instantBank();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')), bankGateway: bank });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    bankId = await linkBank(app, token);
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    const byName = (n: string) => (jars.body as { id: string; name: string }[]).find((j) => j.name === n)!.id;
    travel = byName('Du lịch');
    essentials = byName('Thiết yếu');
  });

  it('withdraws from the wallet', async () => {
    await setBalances(uid, { wallet: 300_000 });
    const res = await withdraw({ from: { kind: 'wallet' }, linkedBankId: bankId, amount: 120_000 });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'withdraw',
      title: 'Rút tiền từ Ví về Vietcombank',
      amount: 120_000,
      direction: 'out',
      status: 'success',
      source: { kind: 'wallet', id: null, label: 'Ví' },
      target: { kind: 'bank', id: bankId, label: 'Vietcombank ****6789' },
      failureReason: null,
    });
    expect((await readBalances(uid)).wallet).toBe(180_000);
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      { title: 'Rút tiền thành công', body: 'Đã rút 120.000 đ từ Ví về Vietcombank ****6789.', txId: res.body.id },
    ]);
  });

  it('withdraws from a savings jar', async () => {
    await setBalances(uid, { jars: { [travel]: 200_000 } });
    const res = await withdraw({ from: { kind: 'jar', id: travel }, linkedBankId: bankId, amount: 200_000 });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      title: 'Rút tiền từ hũ Du lịch về Vietcombank',
      status: 'success',
      source: { kind: 'jar', id: travel, label: 'Du lịch' },
    });
    expect((await readBalances(uid)).jars[travel]).toBe(0);
  });

  it('400 insufficient_balance when withdrawing more than the balance; nothing recorded', async () => {
    await setBalances(uid, { wallet: 100_000 });
    const res = await withdraw({ from: { kind: 'wallet' }, linkedBankId: bankId, amount: 100_001 });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('insufficient_balance');
    expect((await readBalances(uid)).wallet).toBe(100_000);
    expect(await countDocs('transactions')).toBe(0);
    expect(await countDocs('notifications')).toBe(0);
    expect(bank.requests).toHaveLength(0);
  });

  it('400 jar_not_savings when withdrawing from a non-savings jar, even with enough money', async () => {
    await setBalances(uid, { jars: { [essentials]: 500_000 } });
    const res = await withdraw({ from: { kind: 'jar', id: essentials }, linkedBankId: bankId, amount: 10_000 });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('jar_not_savings');
    expect((await readBalances(uid)).jars[essentials]).toBe(500_000);
    expect(await countDocs('transactions')).toBe(0);
    expect(await countDocs('notifications')).toBe(0);
    expect(bank.requests).toHaveLength(0);
  });

  it('above 50.000.000 đ: failed transaction recorded, balance unchanged', async () => {
    await setBalances(uid, { wallet: 80_000_000 });
    const res = await withdraw({ from: { kind: 'wallet' }, linkedBankId: bankId, amount: 60_000_000 });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ type: 'withdraw', status: 'failed', failureReason: 'bank_limit_exceeded' });
    expect((await readBalances(uid)).wallet).toBe(80_000_000);
    expect(await countDocs('transactions')).toBe(1);
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs[0]?.get('title')).toBe('Rút tiền thất bại');
  });

  it('balance spent while the bank was answering → 400, nothing recorded', async () => {
    await setBalances(uid, { wallet: 100_000 });
    const process = bank.process.bind(bank);
    bank.process = async (req) => {
      await setBalances(uid, { wallet: 10_000 });
      return process(req);
    };
    const res = await withdraw({ from: { kind: 'wallet' }, linkedBankId: bankId, amount: 50_000 });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('insufficient_balance');
    expect((await readBalances(uid)).wallet).toBe(10_000);
    expect(await countDocs('transactions')).toBe(0);
  });

  it('404 linked_bank_not_found for an unknown card', async () => {
    await setBalances(uid, { wallet: 100_000 });
    const res = await withdraw({ from: { kind: 'wallet' }, linkedBankId: 'nope123', amount: 10_000 });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('linked_bank_not_found');
  });
});
