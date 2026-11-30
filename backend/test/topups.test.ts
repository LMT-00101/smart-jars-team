import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { TX_CODE_PATTERN } from '../src/services/tx_code';
import { fakeClock, instantBank, linkBank, readBalances, registerUser, resetEmulators } from './helpers';

const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/topups', () => {
  let app: ReturnType<typeof createApp>;
  let bank: ReturnType<typeof instantBank>;
  let token: string;
  let uid: string;
  let bankId: string;
  let travel: string;

  const topup = (body: object) => request(app).post('/api/v1/topups').set(auth(token)).send(body);
  const countDocs = async (sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  beforeEach(async () => {
    await resetEmulators();
    bank = instantBank();
    app = createApp({ clock: fakeClock(NOW), bankGateway: bank });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    bankId = await linkBank(app, token);
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    travel = (jars.body as { id: string; name: string }[]).find((j) => j.name === 'Du lịch')!.id;
  });

  it('tops up the wallet: balance, success transaction, notification', async () => {
    const res = await topup({ linkedBankId: bankId, to: { kind: 'wallet' }, amount: 500_000, note: 'Lương' });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'topup',
      title: 'Nạp tiền vào Ví từ Vietcombank',
      amount: 500_000,
      direction: 'in',
      status: 'success',
      source: { kind: 'bank', id: bankId, label: 'Vietcombank ****6789' },
      target: { kind: 'wallet', id: null, label: 'Ví' },
      note: 'Lương',
      failureReason: null,
      createdAt: NOW.toISOString(),
    });
    expect(res.body.code).toMatch(TX_CODE_PATTERN);
    expect((await readBalances(uid)).wallet).toBe(500_000);
    expect(bank.requests).toEqual([
      { kind: 'topup', amount: 500_000, bankBin: '970436', accountMasked: '****6789' },
    ]);

    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      {
        title: 'Nạp tiền thành công',
        body: 'Đã nạp 500.000 đ vào Ví từ Vietcombank ****6789.',
        read: false,
        txId: res.body.id,
      },
    ]);
  });

  it('tops up a jar directly', async () => {
    const res = await topup({ linkedBankId: bankId, to: { kind: 'jar', id: travel }, amount: 50_000_000 });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      title: 'Nạp tiền vào hũ Du lịch từ Vietcombank',
      status: 'success',
      target: { kind: 'jar', id: travel, label: 'Du lịch' },
    });
    const balances = await readBalances(uid);
    expect(balances.jars[travel]).toBe(50_000_000);
    expect(balances.wallet).toBe(0);
  });

  it('above 50.000.000 đ: bank rejects → failed transaction recorded, balance unchanged', async () => {
    const res = await topup({ linkedBankId: bankId, to: { kind: 'wallet' }, amount: 50_000_001 });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'topup',
      status: 'failed',
      failureReason: 'bank_limit_exceeded',
      amount: 50_000_001,
    });
    expect((await readBalances(uid)).wallet).toBe(0);
    const stored = await db.doc(`users/${uid}/transactions/${res.body.id}`).get();
    expect(stored.get('status')).toBe('failed');
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      {
        title: 'Nạp tiền thất bại',
        body: 'Ngân hàng từ chối nạp 50.000.001 đ vào Ví: vượt hạn mức 50.000.000 đ/giao dịch.',
        txId: res.body.id,
      },
    ]);
  });

  it('404 linked_bank_not_found for an unknown card; nothing recorded, bank not called', async () => {
    const res = await topup({ linkedBankId: 'nope123', to: { kind: 'wallet' }, amount: 10_000 });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('linked_bank_not_found');
    expect(bank.requests).toHaveLength(0);
    expect(await countDocs('transactions')).toBe(0);
  });

  it('404 jar_not_found for an unknown jar', async () => {
    const res = await topup({ linkedBankId: bankId, to: { kind: 'jar', id: 'nope123' }, amount: 10_000 });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('jar_not_found');
    expect(bank.requests).toHaveLength(0);
  });

  it("cannot use another user's card", async () => {
    const other = await registerUser(app, '0987654321');
    const res = await request(app)
      .post('/api/v1/topups')
      .set(auth(other.idToken))
      .send({ linkedBankId: bankId, to: { kind: 'wallet' }, amount: 10_000 });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('linked_bank_not_found');
  });

  it.each([
    [{ to: { kind: 'wallet' }, amount: 10_000 }],
    [{ linkedBankId: 'x', to: { kind: 'wallet' }, amount: 0 }],
    [{ linkedBankId: 'x', to: { kind: 'wallet' }, amount: 1.5 }],
    [{ linkedBankId: 'x', to: { kind: 'jar' }, amount: 1000 }],
  ])('422 for invalid input %#', async (body) => {
    const res = await topup(body);
    expect(res.status).toBe(422);
  });
});
