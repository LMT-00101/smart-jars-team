import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { TX_CODE_PATTERN } from '../src/services/tx_code';
import { fakeClock, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const PHONE = '0912345678';
const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/expenses', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;
  let essentials: string;

  const spend = (body: object) => request(app).post('/api/v1/expenses').set(auth(token)).send(body);
  const countDocs = async (sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(NOW) });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    essentials = (jars.body as { id: string; name: string }[]).find((j) => j.name === 'Thiết yếu')!.id;
  });

  it('spends from a jar with enough money', async () => {
    await setBalances(uid, { jars: { [essentials]: 300_000 } });
    const res = await spend({ jarId: essentials, amount: 45_000, category: 'food', note: 'Phở' });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({
      type: 'expense',
      title: 'Chi tiêu Ăn uống',
      amount: 45_000,
      direction: 'out',
      status: 'success',
      source: { kind: 'jar', id: essentials, label: 'Thiết yếu' },
      target: { kind: 'merchant', id: null, label: 'Ăn uống' },
      category: 'food',
      note: 'Phở',
      createdAt: NOW.toISOString(),
    });
    expect(res.body.code).toMatch(TX_CODE_PATTERN);
    expect((await readBalances(uid)).jars[essentials]).toBe(255_000);

    const notifications = await db.collection(`users/${uid}/notifications`).get();
    expect(notifications.docs.map((d) => d.data())).toMatchObject([
      { body: 'Đã chi 45.000 đ từ hũ Thiết yếu (Ăn uống).', read: false, txId: res.body.id },
    ]);
  });

  it('dates the transaction at spentAt (code keeps today)', async () => {
    await setBalances(uid, { jars: { [essentials]: 100_000 } });
    const res = await spend({
      jarId: essentials,
      amount: 10_000,
      category: 'transport',
      spentAt: '2026-11-01T08:30:00+07:00',
    });
    expect(res.status).toBe(201);
    expect(res.body.createdAt).toBe('2026-11-01T01:30:00.000Z');
    expect(res.body.code.slice(0, 8)).toBe('SJ261121');
  });

  it('400 insufficient_balance and changes nothing', async () => {
    await setBalances(uid, { wallet: 1_000_000, jars: { [essentials]: 20_000 } });
    const res = await spend({ jarId: essentials, amount: 20_001, category: 'food' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('insufficient_balance');
    const balances = await readBalances(uid);
    expect(balances.jars[essentials]).toBe(20_000);
    expect(balances.wallet).toBe(1_000_000);
    expect(await countDocs('transactions')).toBe(0);
  });

  it('two concurrent expenses never make the balance negative', async () => {
    await setBalances(uid, { jars: { [essentials]: 100_000 } });
    const body = { jarId: essentials, amount: 70_000, category: 'shopping' };
    const results = await Promise.all([spend(body), spend(body)]);
    expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
    expect((await readBalances(uid)).jars[essentials]).toBe(30_000);
    expect(await countDocs('transactions')).toBe(1);
  });

  it('404 jar_not_found', async () => {
    const res = await spend({ jarId: 'missing', amount: 1000, category: 'food' });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('jar_not_found');
  });

  it('422 for a spentAt in the future', async () => {
    await setBalances(uid, { jars: { [essentials]: 100_000 } });
    const res = await spend({
      jarId: essentials,
      amount: 1000,
      category: 'food',
      spentAt: '2026-11-21T04:00:00Z',
    });
    expect(res.status).toBe(422);
    expect((await readBalances(uid)).jars[essentials]).toBe(100_000);
  });

  it.each([
    [{ amount: 1000, category: 'food' }],
    [{ jarId: 'x', amount: 1000, category: 'gambling' }],
    [{ jarId: 'x', amount: 0, category: 'food' }],
    [{ jarId: 'x', amount: 99.5, category: 'food' }],
    [{ jarId: 'x', amount: 1000, category: 'food', spentAt: 'yesterday' }],
    [{ jarId: 'x', amount: 1000, category: 'food', note: 'x'.repeat(201) }],
  ])('422 for invalid body %j', async (body) => {
    const res = await spend(body);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });
});
