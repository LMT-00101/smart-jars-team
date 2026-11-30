import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { carrierOf, TOPUP_AMOUNTS } from '../src/services/carriers';
import { MockPhoneTopupGateway } from '../src/services/phone_topup_gateway';
import { topupOrderCode } from '../src/services/phone_topup_service';
import { fakeClock, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('carrierOf', () => {
  it.each([
    ['0861234567', 'Viettel'],
    ['0971234567', 'Viettel'],
    ['0321234567', 'Viettel'],
    ['0391234567', 'Viettel'],
    ['0911234567', 'Vinaphone'],
    ['0831234567', 'Vinaphone'],
    ['0901234567', 'MobiFone'],
    ['0701234567', 'MobiFone'],
    ['0791234567', 'MobiFone'],
    ['0921234567', 'Vietnamobile'],
    ['0521234567', 'Vietnamobile'],
    ['0561234567', 'Vietnamobile'],
    ['0581234567', 'Vietnamobile'],
    ['0991234567', 'Gmobile'],
    ['0591234567', 'Gmobile'],
  ])('%s → %s', (phone, carrier) => {
    expect(carrierOf(phone)).toBe(carrier);
  });

  it('unknown prefixes → null', () => {
    expect(carrierOf('0201234567')).toBeNull();
    expect(carrierOf('0501234567')).toBeNull();
  });

  it('order code is TU + 8 characters', () => {
    expect(topupOrderCode()).toMatch(/^TU[A-Z0-9]{8}$/);
  });
});

describe('POST /api/v1/phone-topups', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let travel: string;

  const topup = (body: object) => request(app).post('/api/v1/phone-topups').set(auth(token)).send(body);
  const count = async (sub: string) => (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    travel = (jars.body as { id: string; name: string }[]).find((j) => j.name === 'Du lịch')!.id;
    await setBalances(uid, { wallet: 300_000, jars: { [travel]: 100_000 } });
  });

  it('tops up from the wallet: phoneTopup with order, balance debited, notification', async () => {
    const res = await topup({ phone: '0987654321', amount: 50_000, from: { kind: 'wallet' } });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'phoneTopup',
      title: 'Nạp tiền điện thoại Viettel',
      amount: 50_000,
      direction: 'out',
      status: 'success',
      source: { kind: 'wallet', id: null, label: 'Ví' },
      target: { kind: 'phone', id: '0987654321', label: 'Viettel 0987654321' },
      category: 'bills',
      failureReason: null,
      order: {
        originalPrice: 50_000,
        discount: 0,
        service: 'Nạp tiền điện thoại Viettel',
        description: 'Nạp 50.000 đ cho 0987654321',
      },
    });
    expect(res.body.order.orderCode).toMatch(/^TU[A-Z0-9]{8}$/);
    expect((await readBalances(uid)).wallet).toBe(250_000);
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      {
        title: 'Nạp tiền điện thoại thành công',
        body: 'Đã nạp 50.000 đ cho 0987654321 (Viettel) từ Ví.',
        txId: res.body.id,
      },
    ]);

    const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
    expect(history.body.totalSpent).toBe(50_000);
  });

  it('tops up my own number from a jar', async () => {
    const res = await topup({ phone: '0912345678', amount: 100_000, from: { kind: 'jar', id: travel } });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      title: 'Nạp tiền điện thoại Vinaphone',
      source: { kind: 'jar', id: travel, label: 'Du lịch' },
    });
    expect((await readBalances(uid)).jars[travel]).toBe(0);
  });

  it('carrier refusal (number ending in 0000) → 201 failed, no debit, failure notification', async () => {
    const res = await topup({ phone: '0987650000', amount: 20_000, from: { kind: 'wallet' } });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ type: 'phoneTopup', status: 'failed', failureReason: 'carrier_rejected' });
    expect((await readBalances(uid)).wallet).toBe(300_000);
    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      {
        title: 'Nạp tiền điện thoại thất bại',
        body: 'Không nạp được 20.000 đ cho 0987650000 (Viettel): nhà mạng từ chối giao dịch.',
      },
    ]);
    const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
    expect(history.body.totalSpent).toBe(0);
  });

  it('uses the injected gateway', async () => {
    const calls: unknown[] = [];
    app = createApp({
      clock: fakeClock(new Date('2026-11-21T03:00:00Z')),
      phoneTopupGateway: {
        process: (req) => {
          calls.push(req);
          return Promise.resolve({ approved: false, reason: 'carrier_rejected' });
        },
      },
    });
    const res = await topup({ phone: '0901234567', amount: 10_000, from: { kind: 'wallet' } });
    expect(res.body.status).toBe('failed');
    expect(calls).toEqual([{ phone: '0901234567', carrier: 'MobiFone', amount: 10_000 }]);
    expect(MockPhoneTopupGateway.REJECTED_SUFFIX).toBe('0000');
  });

  it('400 insufficient_balance before asking the carrier; nothing written', async () => {
    const res = await topup({ phone: '0987654321', amount: 500_000, from: { kind: 'wallet' } });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('insufficient_balance');
    expect(await count('transactions')).toBe(0);
    expect(await count('notifications')).toBe(0);
  });

  it('400 unsupported_carrier for an unknown prefix', async () => {
    const res = await topup({ phone: '0201234567', amount: 10_000, from: { kind: 'wallet' } });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('unsupported_carrier');
    expect(await count('transactions')).toBe(0);
  });

  it('404 jar_not_found', async () => {
    const res = await topup({ phone: '0987654321', amount: 10_000, from: { kind: 'jar', id: 'nope' } });
    expect(res.status).toBe(404);
  });

  it.each([
    ['odd amount', { phone: '0987654321', amount: 15_000, from: { kind: 'wallet' } }],
    ['bad phone', { phone: '987654321', amount: 10_000, from: { kind: 'wallet' } }],
    ['missing source', { phone: '0987654321', amount: 10_000 }],
    ['extra field', { phone: '0987654321', amount: 10_000, from: { kind: 'wallet' }, carrier: 'Viettel' }],
  ])('422: %s', async (_name, body) => {
    const res = await topup(body);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it('allowed amounts', () => {
    expect(TOPUP_AMOUNTS).toEqual([10_000, 20_000, 50_000, 100_000, 200_000, 500_000]);
  });

  it('two concurrent top-ups never make the balance negative', async () => {
    await setBalances(uid, { wallet: 300_000 });
    const body = { phone: '0987654321', amount: 200_000, from: { kind: 'wallet' } };
    const results = await Promise.all([topup(body), topup(body)]);
    expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
    expect((await readBalances(uid)).wallet).toBe(100_000);
  });

  it('401 without a token', async () => {
    expect((await request(app).post('/api/v1/phone-topups').send({})).status).toBe(401);
  });
});
