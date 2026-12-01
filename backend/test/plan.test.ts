import { Timestamp } from 'firebase-admin/firestore';
import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { budgetPercent, budgetStatus } from '../src/services/budget_service';
import { MAX_AMOUNT } from '../src/services/money';
import { defaultPercents, expectedAmounts } from '../src/services/plan_service';
import { fakeClock, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const PHONE = '0912345678';
const NOW = new Date('2026-11-21T03:00:00Z');
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

/** The 6-jar method on the 6 default jars (spending: Thiết yếu, Mua sắm, Học tập). */
const SIX = { 'Thiết yếu': 55, 'Khẩn cấp': 10, 'Du lịch': 10, 'Mua sắm': 10, 'Học tập': 10, 'Đầu tư': 5 };

const jarsOf = (names: string[]) => names.map((name, order) => ({ id: name, name, order }));

describe('budgetStatus / budgetPercent', () => {
  it('thresholds on exact integers', () => {
    expect(budgetStatus(0, 1_000_000)).toBe('ok');
    expect(budgetStatus(799_999, 1_000_000)).toBe('ok');
    expect(budgetStatus(800_000, 1_000_000)).toBe('warning');
    expect(budgetStatus(999_999, 1_000_000)).toBe('warning');
    expect(budgetStatus(1_000_000, 1_000_000)).toBe('exceeded');
    expect(budgetStatus(1_050_000, 1_000_000)).toBe('exceeded');
  });

  it('percent has one decimal', () => {
    expect(budgetPercent(800_000, 1_000_000)).toBe(80);
    expect(budgetPercent(1_050_000, 1_000_000)).toBe(105);
    expect(budgetPercent(333_333, 1_000_000)).toBe(33.3);
    expect(budgetPercent(799_960, 1_000_000)).toBe(80); // shown as 80.0 but status stays ok
    expect(budgetStatus(799_960, 1_000_000)).toBe('ok');
  });
});

describe('expectedAmounts', () => {
  const six = jarsOf(Object.keys(SIX));
  const sixPercents = new Map(Object.entries(SIX));

  it('splits 10.000.001 đ by 55/10/10/10/10/5 and the total is exact (leftover → largest percent)', () => {
    const amounts = expectedAmounts(10_000_001, six, sixPercents);
    expect(amounts.get('Thiết yếu')).toBe(5_500_001);
    expect(amounts.get('Khẩn cấp')).toBe(1_000_000);
    expect(amounts.get('Du lịch')).toBe(1_000_000);
    expect(amounts.get('Mua sắm')).toBe(1_000_000);
    expect(amounts.get('Học tập')).toBe(1_000_000);
    expect(amounts.get('Đầu tư')).toBe(500_000);
    expect([...amounts.values()].reduce((a, b) => a + b, 0)).toBe(10_000_001);
  });

  it('always adds up to the income when the percents total 100', () => {
    for (const income of [1, 7, 99, 101, 999_999_999_999, 1_000_000_000_000]) {
      const sum = [...expectedAmounts(income, six, sixPercents).values()].reduce((a, b) => a + b, 0);
      expect(sum).toBe(income);
    }
  });

  it('a tie on the largest percent goes to the lower order', () => {
    const jars = jarsOf(['A', 'B']);
    const amounts = expectedAmounts(101, jars, new Map([['A', 50], ['B', 50]]));
    expect(amounts.get('A')).toBe(51);
    expect(amounts.get('B')).toBe(50);
  });

  it('odd percents: 10 đ by 33/33/34 → 3, 3, 4', () => {
    const jars = jarsOf(['A', 'B', 'C']);
    const amounts = expectedAmounts(10, jars, new Map([['A', 33], ['B', 33], ['C', 34]]));
    expect([amounts.get('A'), amounts.get('B'), amounts.get('C')]).toEqual([3, 3, 4]);
  });

  it('0% jars are left out; a total other than 100 gets no leftover', () => {
    const jars = jarsOf(['A', 'B']);
    const amounts = expectedAmounts(1001, jars, new Map([['A', 90], ['B', 0]]));
    expect(amounts.has('B')).toBe(false);
    expect(amounts.get('A')).toBe(900); // floor(900.9), no dump while the total is 90
  });
});

describe('defaultPercents', () => {
  it('matches the default jars by name', () => {
    const p = defaultPercents(jarsOf(Object.keys(SIX)));
    expect([...p.values()]).toEqual([55, 10, 10, 10, 10, 5]);
  });

  it('a renamed default jar keeps the percent of its slot; a user-made jar is 0', () => {
    const jars = [
      { id: 'a', name: 'Ăn uống', order: 0 },
      { id: 'b', name: 'Khẩn cấp', order: 1 },
      { id: 'c', name: 'Sở thích', order: 6 },
    ];
    const p = defaultPercents(jars);
    expect(p.get('a')).toBe(55);
    expect(p.get('b')).toBe(10);
    expect(p.get('c')).toBe(0);
  });
});

describe('monthly plan API', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let token: string;
  let uid: string;
  let ids: Record<string, string>;

  const body = (income: number, byName: Record<string, number>) => ({
    income,
    percents: Object.fromEntries(Object.entries(byName).map(([name, p]) => [ids[name]!, p])),
  });
  const put = (b: object, t = token) => request(app).put('/api/v1/plan').set(auth(t)).send(b);
  const savePlan = (income = 10_000_000, byName: Record<string, number> = SIX) =>
    put(body(income, byName)).expect(200);
  const getPlan = async () => (await request(app).get('/api/v1/plan').set(auth(token)).expect(200)).body;
  const progress = async (query = '') =>
    (await request(app).get(`/api/v1/plan/progress${query}`).set(auth(token)).expect(200)).body;
  const item = async (name: string, query = '') =>
    (await progress(query)).items.find((i: { jarName: string }) => i.jarName === name);
  const distribute = (amount: unknown) =>
    request(app).post('/api/v1/plan/distribute').set(auth(token)).send({ amount });
  const spend = (amount: number, name = 'Thiết yếu', extra: object = {}) =>
    request(app)
      .post('/api/v1/expenses')
      .set(auth(token))
      .send({ jarId: ids[name], amount, category: 'food', ...extra });
  const alerts = async () =>
    (await db.collection(`users/${uid}/notifications`).orderBy('createdAt').get()).docs
      .map((d) => d.data())
      .filter((n) => n.type !== undefined);
  const budgetDoc = async (name: string) => db.doc(`users/${uid}/budgets/${ids[name]}`).get();
  const count = async (sub: string) => (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;
  const richJars = () =>
    setBalances(uid, {
      wallet: 50_000_000,
      jars: Object.fromEntries(Object.values(ids).map((id) => [id, 20_000_000])),
    });

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(NOW);
    app = createApp({ clock });
    ({ idToken: token, uid } = await registerUser(app, PHONE));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    ids = Object.fromEntries((jars.body as { id: string; name: string }[]).map((j) => [j.name, j.id]));
  });

  describe('GET /plan', () => {
    it('without a saved plan returns the 6-jar defaults and no amounts', async () => {
      const plan = await getPlan();
      expect(plan).toMatchObject({ exists: false, income: null, percentTotal: 100 });
      const byName = Object.fromEntries(plan.items.map((i: { jarName: string; percent: number }) => [i.jarName, i.percent]));
      expect(byName).toEqual(SIX);
      expect(plan.items.every((i: { amount: number | null }) => i.amount === null)).toBe(true);
      expect(plan.items.find((i: { jarName: string }) => i.jarName === 'Khẩn cấp').isSavings).toBe(true);
    });

    it('a renamed default jar keeps its slot, a new jar is 0%, a deleted jar leaves less than 100', async () => {
      await request(app).patch(`/api/v1/jars/${ids['Thiết yếu']}`).set(auth(token)).send({ name: 'Ăn uống' }).expect(200);
      await request(app)
        .post('/api/v1/jars')
        .set(auth(token))
        .send({ name: 'Sở thích', icon: 'gift', color: '#123456' })
        .expect(201);
      let plan = await getPlan();
      const pct = (n: string) => plan.items.find((i: { jarName: string }) => i.jarName === n).percent;
      expect(pct('Ăn uống')).toBe(55);
      expect(pct('Sở thích')).toBe(0);
      expect(plan.percentTotal).toBe(100);

      await request(app).delete(`/api/v1/jars/${ids['Học tập']}`).set(auth(token)).expect(204);
      plan = await getPlan();
      expect(plan.percentTotal).toBe(90);
    });

    it('401 without a token', async () => {
      expect((await request(app).get('/api/v1/plan')).status).toBe(401);
    });
  });

  describe('PUT /plan', () => {
    it('saves, returns the planned amounts and GET returns the same', async () => {
      const res = await savePlan(10_000_000);
      expect(res.body).toMatchObject({ exists: true, income: 10_000_000, percentTotal: 100 });
      const amount = (n: string) => res.body.items.find((i: { jarName: string }) => i.jarName === n).amount;
      expect(amount('Thiết yếu')).toBe(5_500_000);
      expect(amount('Đầu tư')).toBe(500_000);
      expect(await getPlan()).toEqual(res.body);
    });

    it('10.000.001 đ: the amounts add up exactly (leftover to the largest percent)', async () => {
      const res = await savePlan(10_000_001);
      const amounts = res.body.items.map((i: { amount: number }) => i.amount);
      expect(amounts.reduce((a: number, b: number) => a + b, 0)).toBe(10_000_001);
      expect(amounts[0]).toBe(5_500_001);
    });

    it.each([
      [{ 'Thiết yếu': 99 }],
      [{ 'Thiết yếu': 60, 'Mua sắm': 41 }],
      [{ 'Thiết yếu': 0 }],
      [{ 'Thiết yếu': 50, 'Mua sắm': 49 }],
    ])('a total other than 100 (%j) is rejected with 400 plan_percent_not_100', async (percents) => {
      const res = await put(body(10_000_000, percents));
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('plan_percent_not_100');
      expect((await getPlan()).exists).toBe(false);
    });

    it('jars left out count as 0%', async () => {
      const res = await savePlan(1_000_000, { 'Thiết yếu': 60, 'Mua sắm': 40 });
      expect(res.body.items.find((i: { jarName: string }) => i.jarName === 'Du lịch').percent).toBe(0);
    });

    it.each([[0], [-1], [1.5], [MAX_AMOUNT + 1], ['1000']])('rejects income %s with 422', async (income) => {
      const res = await put({ income, percents: { [ids['Thiết yếu']!]: 100 } });
      expect(res.status).toBe(422);
    });

    it.each([[101], [-1], [12.5], ['50']])('rejects percent %s with 422', async (percent) => {
      const res = await put({ income: 1000, percents: { [ids['Thiết yếu']!]: percent } });
      expect(res.status).toBe(422);
    });

    it('unknown jar → 404 jar_not_found; unknown field → 422', async () => {
      const res = await put({ income: 1000, percents: { nope: 100 } });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('jar_not_found');
      expect((await put({ ...body(1000, { 'Thiết yếu': 100 }), extra: 1 })).status).toBe(422);
    });

    it('another user cannot plan with my jars', async () => {
      const other = await registerUser(app, '0987654321');
      const res = await put(body(1000, { 'Thiết yếu': 100 }), other.idToken);
      expect(res.status).toBe(404);
    });

    it('derives limits only for spending jars with an amount > 0 and cleans up stale ones', async () => {
      await savePlan(10_000_000);
      expect((await budgetDoc('Thiết yếu')).get('limit')).toBe(5_500_000);
      expect((await budgetDoc('Mua sắm')).get('limit')).toBe(1_000_000);
      expect((await budgetDoc('Học tập')).get('limit')).toBe(1_000_000);
      for (const savings of ['Khẩn cấp', 'Du lịch', 'Đầu tư']) {
        expect((await budgetDoc(savings)).exists).toBe(false);
      }
      await savePlan(10_000_000, { 'Thiết yếu': 100 }); // other jars go to 0%
      expect((await budgetDoc('Mua sắm')).exists).toBe(false);
      expect((await budgetDoc('Thiết yếu')).get('limit')).toBe(10_000_000);
    });
  });

  describe('alerts (spending jars)', () => {
    it('10.000.000 / Thiết yếu 55% → 5.500.000: 4.400.000 = 80% warning, +1.200.000 = exceeded, exactly 2 notifications', async () => {
      await savePlan(10_000_000);
      await richJars();

      await spend(4_399_999).expect(201);
      expect(await alerts()).toHaveLength(0);
      await spend(1).expect(201); // 4.400.000
      expect(await item('Thiết yếu')).toMatchObject({
        kind: 'spending',
        planned: 5_500_000,
        used: 4_400_000,
        remaining: 1_100_000,
        usedPercent: 80,
        status: 'warning',
      });
      clock.advance(1000); // notifications are ordered by createdAt
      await spend(1_200_000).expect(201); // 5.600.000
      expect(await item('Thiết yếu')).toMatchObject({
        used: 5_600_000,
        remaining: -100_000,
        usedPercent: 101.8,
        status: 'exceeded',
      });
      await spend(10_000).expect(201); // still above: nothing more

      const notes = await alerts();
      expect(notes.map((n) => n.type)).toEqual(['budgetWarning', 'budgetExceeded']);
      expect(notes[0]!.title).toBe('Hũ Thiết yếu sắp hết kế hoạch chi');
      expect(notes[0]!.body).toContain('80,0% kế hoạch chi tháng 11/2026 (4.400.000 đ / 5.500.000 đ)');
      expect(notes[1]!.title).toBe('Hũ Thiết yếu đã vượt kế hoạch');
      expect(notes[1]!.body).toContain('101,8%');
      expect(typeof notes[1]!.txId).toBe('string');
    });

    it('GET /notifications exposes the type (older notifications are "transaction")', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await spend(9_000_000).expect(201);
      const res = await request(app).get('/api/v1/notifications').set(auth(token)).expect(200);
      expect((res.body.items as { type: string }[]).map((n) => n.type).sort()).toEqual(['budgetWarning', 'transaction']);
    });

    it('one spend jumping over both thresholds sends only "exceeded"', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await spend(10_500_000).expect(201);
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetExceeded']);
      await spend(1000).expect(201);
      expect(await alerts()).toHaveLength(1);
    });

    it('a new month starts again from 0 and alerts again', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await spend(9_000_000).expect(201);
      clock.advance(10 * 24 * 3600 * 1000); // 2026-12-01
      expect(await item('Thiết yếu')).toMatchObject({ used: 0, status: 'ok' });
      await spend(9_000_000).expect(201);
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning', 'budgetWarning']);
    });

    it('savings jars and 0% jars are never warned or tracked', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 60, 'Du lịch': 40 });
      await richJars();
      await spend(19_000_000, 'Du lịch').expect(201); // savings jar with 40%
      await spend(19_000_000, 'Mua sắm').expect(201); // 0%
      expect(await alerts()).toHaveLength(0);
      const names = (await progress()).items.map((i: { jarName: string }) => i.jarName);
      expect(names).toEqual(['Thiết yếu', 'Du lịch']);
    });

    it('does not count or alert on insufficient balance', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await setBalances(uid, { jars: { [ids['Thiết yếu']!]: 1000 } });
      await spend(9_000_000).expect(400);
      expect(await item('Thiết yếu')).toMatchObject({ used: 0 });
      expect(await alerts()).toHaveLength(0);
    });

    it('spending from before the plan existed is counted; saving the plan sends nothing', async () => {
      await richJars();
      await spend(4_600_000).expect(201); // no plan yet
      await savePlan(10_000_000); // 4.6M of 5.5M = 83.6%
      expect(await item('Thiết yếu')).toMatchObject({ used: 4_600_000, status: 'warning' });
      expect(await alerts()).toHaveLength(0);
      await spend(10_000).expect(201); // flag already set silently
      expect(await alerts()).toHaveLength(0);
      await spend(1_000_000).expect(201); // crosses 100%
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetExceeded']);
    });

    it('a month without a counter is computed from its transactions', async () => {
      await richJars();
      await spend(500_000).expect(201);
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await db.doc(`users/${uid}/budgets/${ids['Thiết yếu']}`).update({ months: {} }); // like older data
      expect(await item('Thiết yếu')).toMatchObject({ used: 500_000 });
      await spend(8_500_000).expect(201); // seeds 500.000 then adds → 9.000.000
      expect(await item('Thiết yếu')).toMatchObject({ used: 9_000_000, status: 'warning' });
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning']);
    });

    it('changing the plan mid-month re-derives limits and flags without announcing anything', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await spend(9_000_000).expect(201);
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning']);

      await savePlan(20_000_000, { 'Thiết yếu': 100 }); // 9M of 20M = 45%
      expect(await item('Thiết yếu')).toMatchObject({ planned: 20_000_000, usedPercent: 45, status: 'ok' });
      expect(await alerts()).toHaveLength(1);
      await spend(7_000_000).expect(201); // 16M = 80% → warns again (flag was re-armed)
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning', 'budgetWarning']);

      await savePlan(5_000_000, { 'Thiết yếu': 100 }); // 16M of 5M: exceeded, but silent
      expect(await item('Thiết yếu')).toMatchObject({ status: 'exceeded', remaining: -11_000_000 });
      expect(await alerts()).toHaveLength(2);
      await spend(1000).expect(201);
      expect(await alerts()).toHaveLength(2);
    });

    it('receipts and phone top-ups from a spending jar alert like expenses', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 5, 'Mua sắm': 95 }); // Thiết yếu limit 500.000
      await richJars();
      await request(app)
        .post('/api/v1/receipts')
        .set(auth(token))
        .send({
          jarId: ids['Thiết yếu'],
          merchant: 'Siêu thị',
          purchasedAt: '2026-11-21',
          total: 450_000,
          items: [{ name: 'Đồ ăn', qty: 1, unitPrice: 450_000, amount: 450_000 }],
          category: 'food',
          ocrSource: 'manual',
        })
        .expect(201);
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning']);

      clock.advance(1000); // notifications are ordered by createdAt
      await request(app)
        .post('/api/v1/phone-topups')
        .set(auth(token))
        .send({ phone: '0987654321', amount: 50_000, from: { kind: 'jar', id: ids['Thiết yếu'] } })
        .expect(201);
      expect(await item('Thiết yếu')).toMatchObject({ used: 500_000, status: 'exceeded' });
      expect((await alerts()).map((n) => n.type)).toEqual(['budgetWarning', 'budgetExceeded']);

      // From the wallet: not this jar's spending.
      await request(app)
        .post('/api/v1/phone-topups')
        .set(auth(token))
        .send({ phone: '0987654321', amount: 50_000, from: { kind: 'wallet' } })
        .expect(201);
      expect(await item('Thiết yếu')).toMatchObject({ used: 500_000 });
    });

    it('a back-dated receipt counts in its own month and does not alert', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await request(app)
        .post('/api/v1/receipts')
        .set(auth(token))
        .send({
          jarId: ids['Thiết yếu'],
          merchant: 'Highlands Coffee',
          purchasedAt: '2026-10-15',
          total: 9_000_000,
          items: [{ name: 'Cà phê', qty: 1, unitPrice: 9_000_000, amount: 9_000_000 }],
          category: 'food',
          ocrSource: 'manual',
        })
        .expect(201);
      expect(await item('Thiết yếu', '?month=2026-10')).toMatchObject({ used: 9_000_000, status: 'warning' });
      expect(await item('Thiết yếu')).toMatchObject({ used: 0, status: 'ok' });
      expect(await alerts()).toHaveLength(0);
    });

    it('jar transfers and refund requests: transfers do not count, a refund request still counts', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await request(app)
        .post('/api/v1/jars/transfers')
        .set(auth(token))
        .send({ from: { kind: 'jar', id: ids['Thiết yếu'] }, to: { kind: 'jar', id: ids['Du lịch'] }, amount: 9_000_000 })
        .expect(201);
      expect(await item('Thiết yếu')).toMatchObject({ used: 0 });

      const tx = await spend(3_000_000);
      await request(app).post(`/api/v1/transactions/${tx.body.id}/refund-request`).set(auth(token)).send({}).expect(200);
      expect(await item('Thiết yếu')).toMatchObject({ used: 3_000_000 });
    });

    it('the counter equals the usage recomputed from the history after a mixed sequence', async () => {
      await savePlan(100_000_000, { 'Thiết yếu': 100 });
      await richJars();
      await spend(120_000).expect(201);
      await spend(80_000, 'Thiết yếu', { spentAt: '2026-11-03T05:00:00Z' }).expect(201);
      await spend(50_000, 'Du lịch').expect(201);
      await request(app)
        .post('/api/v1/phone-topups')
        .set(auth(token))
        .send({ phone: '0987654321', amount: 50_000, from: { kind: 'jar', id: ids['Thiết yếu'] } })
        .expect(201);
      await spend(30_000_000).expect(400);

      const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
      const fromHistory = (
        history.body.items as { type: string; status: string; amount: number; source: { id: string | null } }[]
      )
        .filter(
          (t) =>
            t.source.id === ids['Thiết yếu'] &&
            ['success', 'refundRequested'].includes(t.status) &&
            ['expense', 'p2pOut', 'bankTransfer', 'phoneTopup'].includes(t.type),
        )
        .reduce((sum, t) => sum + t.amount, 0);
      expect(fromHistory).toBe(250_000);
      expect(await item('Thiết yếu')).toMatchObject({ used: fromHistory });
      expect((await readBalances(uid)).jars[ids['Thiết yếu']!]).toBe(20_000_000 - fromHistory);
    });
  });

  describe('jar changes keep the limits in sync', () => {
    it('turning a jar into savings removes its limit; back to spending restores it', async () => {
      await savePlan(10_000_000);
      const patch = (isSavings: boolean) =>
        request(app).patch(`/api/v1/jars/${ids['Thiết yếu']}`).set(auth(token)).send({ isSavings }).expect(200);
      await patch(true);
      expect((await budgetDoc('Thiết yếu')).exists).toBe(false);
      expect(await item('Thiết yếu')).toMatchObject({ kind: 'savings' });
      await patch(false);
      expect((await budgetDoc('Thiết yếu')).get('limit')).toBe(5_500_000);
      expect(await item('Thiết yếu')).toMatchObject({ kind: 'spending', planned: 5_500_000 });
    });

    it('a savings jar turned into a spending jar without a percent gets no limit', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 100 });
      await request(app).patch(`/api/v1/jars/${ids['Du lịch']}`).set(auth(token)).send({ isSavings: false }).expect(200);
      expect((await budgetDoc('Du lịch')).exists).toBe(false);
    });

    it('deleting a jar drops its percent and limit; the plan then totals less than 100', async () => {
      await savePlan(10_000_000);
      await request(app).delete(`/api/v1/jars/${ids['Học tập']}`).set(auth(token)).expect(204);
      expect((await budgetDoc('Học tập')).exists).toBe(false);
      const plan = await getPlan();
      expect(plan).toMatchObject({ exists: true, percentTotal: 90 });
      expect((await progress()).percentTotal).toBe(90);
      // Cannot distribute until the plan is fixed.
      await setBalances(uid, { wallet: 10_000_000 });
      const res = await distribute(1_000_000);
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('plan_percent_not_100');
    });

    it('a new jar is 0% and does not break the plan', async () => {
      await savePlan(10_000_000);
      await request(app)
        .post('/api/v1/jars')
        .set(auth(token))
        .send({ name: 'Sở thích', icon: 'gift', color: '#123456' })
        .expect(201);
      expect(await getPlan()).toMatchObject({ percentTotal: 100 });
    });
  });

  describe('GET /plan/progress', () => {
    it('without a plan: hasPlan false and no items', async () => {
      expect(await progress()).toMatchObject({ hasPlan: false, income: null, items: [], month: '2026-11' });
    });

    it('totals for spending and savings, and bad month → 422', async () => {
      await savePlan(10_000_000);
      await richJars();
      await spend(1_000_000).expect(201);
      await spend(500_000, 'Mua sắm').expect(201);
      const p = await progress();
      expect(p.totals).toMatchObject({
        spendingPlanned: 7_500_000,
        spendingUsed: 1_500_000,
        spendingRemaining: 6_000_000,
        savingsPlanned: 2_500_000,
      });
      expect(p.items).toHaveLength(6);
      expect(
        (await request(app).get('/api/v1/plan/progress?month=2026-13').set(auth(token))).status,
      ).toBe(422);
    });

    it('savings jars track the NET saved this month: money in minus money out (not failed, not other months)', async () => {
      await savePlan(10_000_000);
      await setBalances(uid, { wallet: 30_000_000, jars: { [ids['Du lịch']!]: 5_000_000 } });
      const move = (from: object, to: object, amount: number) =>
        request(app).post('/api/v1/jars/transfers').set(auth(token)).send({ from, to, amount }).expect(201);
      await move({ kind: 'wallet' }, { kind: 'jar', id: ids['Du lịch'] }, 1_000_000);
      expect(await item('Du lịch')).toMatchObject({
        kind: 'savings',
        planned: 1_000_000,
        saved: 1_000_000,
        savedPercent: 100,
        status: 'none',
        used: null,
      });
      await move({ kind: 'jar', id: ids['Du lịch'] }, { kind: 'wallet' }, 300_000); // withdrawn to the wallet
      expect(await item('Du lịch')).toMatchObject({ saved: 700_000, savedPercent: 70 });
      expect(await item('Du lịch', '?month=2026-10')).toMatchObject({ saved: 0 });
    });

    it('sweeping a savings jar to the wallet brings "đã để dành" back to 0', async () => {
      await savePlan(10_000_000);
      await setBalances(uid, { wallet: 30_000_000 });
      await request(app)
        .post('/api/v1/jars/transfers')
        .set(auth(token))
        .send({ from: { kind: 'wallet' }, to: { kind: 'jar', id: ids['Du lịch'] }, amount: 1_000_000 })
        .expect(201);
      expect(await item('Du lịch')).toMatchObject({ saved: 1_000_000 });
      await request(app)
        .post('/api/v1/jars/sweep')
        .set(auth(token))
        .send({ jarIds: [ids['Du lịch']] })
        .expect(201);
      expect(await item('Du lịch')).toMatchObject({ saved: 0, savedPercent: 0 });
    });

    it('saved is never below 0, and every kind of money out counts (withdraw, p2pOut, bankTransfer, expense, phone top-up)', async () => {
      await savePlan(10_000_000);
      const jar = { kind: 'jar', id: ids['Du lịch'], label: 'Du lịch' };
      const row = (type: string, amount: number, extra: object = {}) =>
        db.collection(`users/${uid}/transactions`).add({
          code: 'SJTEST',
          type,
          title: type,
          amount,
          direction: 'out',
          status: 'success',
          createdAt: Timestamp.fromDate(new Date('2026-11-10T03:00:00Z')),
          source: jar,
          target: { kind: 'merchant', id: null, label: 'x' },
          ...extra,
        });
      await row('topup', 1_000_000, { source: { kind: 'bank', id: 'b', label: 'b' }, target: jar });
      await row('withdraw', 100_000);
      await row('p2pOut', 50_000);
      await row('bankTransfer', 40_000);
      await row('expense', 30_000);
      await row('phoneTopup', 20_000);
      await row('withdraw', 5_000_000, { status: 'failed' }); // failed: ignored
      expect(await item('Du lịch')).toMatchObject({ saved: 760_000 });
      await row('withdraw', 5_000_000); // more out than in this month
      expect(await item('Du lịch')).toMatchObject({ saved: 0 });
    });
  });

  describe('POST /plan/distribute', () => {
    it('splits by the plan from the wallet in one go: balances, 6 jarTransfers, one notification, Tổng chi unchanged', async () => {
      await savePlan(10_000_000);
      await setBalances(uid, { wallet: 10_000_000 });
      const res = await distribute(10_000_000);

      expect(res.status).toBe(201);
      expect(res.body.amount).toBe(10_000_000);
      expect(res.body.items.map((i: { jarName: string; amount: number }) => [i.jarName, i.amount])).toEqual([
        ['Thiết yếu', 5_500_000],
        ['Khẩn cấp', 1_000_000],
        ['Du lịch', 1_000_000],
        ['Mua sắm', 1_000_000],
        ['Học tập', 1_000_000],
        ['Đầu tư', 500_000],
      ]);
      expect(res.body.transactions).toHaveLength(6);
      expect(res.body.transactions[0]).toMatchObject({
        type: 'jarTransfer',
        direction: 'internal',
        status: 'success',
        amount: 5_500_000,
        source: { kind: 'wallet', label: 'Ví' },
        target: { kind: 'jar', id: ids['Thiết yếu'], label: 'Thiết yếu' },
        note: 'Chia thu nhập theo kế hoạch',
      });

      const balances = await readBalances(uid);
      expect(balances.wallet).toBe(0);
      expect(balances.jars[ids['Thiết yếu']!]).toBe(5_500_000);
      expect(balances.jars[ids['Đầu tư']!]).toBe(500_000);
      expect(Object.values(balances.jars).reduce((a, b) => a + b, 0)).toBe(10_000_000);

      expect(await count('transactions')).toBe(6);
      const notes = await db.collection(`users/${uid}/notifications`).get();
      expect(notes.size).toBe(1);
      expect(notes.docs[0]!.data()).toMatchObject({
        title: 'Đã chia thu nhập vào hũ',
        body: 'Đã chia 10.000.000 đ từ Ví vào 6 hũ theo kế hoạch tháng.',
        read: false,
        txId: null,
      });

      const history = await request(app).get('/api/v1/transactions').set(auth(token)).expect(200);
      expect(history.body.totalSpent).toBe(0);
      // Savings jars now show what came in.
      expect(await item('Du lịch')).toMatchObject({ saved: 1_000_000, savedPercent: 100 });
      expect(await item('Thiết yếu')).toMatchObject({ used: 0 });
    });

    it('10.000.001 đ: the extra dong goes to the largest percent and the wallet is emptied', async () => {
      await savePlan(10_000_001);
      await setBalances(uid, { wallet: 10_000_001 });
      const res = await distribute(10_000_001).expect(201);
      expect(res.body.items[0].amount).toBe(5_500_001);
      expect(res.body.items.reduce((s: number, i: { amount: number }) => s + i.amount, 0)).toBe(10_000_001);
      expect((await readBalances(uid)).wallet).toBe(0);
    });

    it('an amount other than the planned income works too, and jars at 0% get nothing', async () => {
      await savePlan(10_000_000, { 'Thiết yếu': 50, 'Du lịch': 50 });
      await setBalances(uid, { wallet: 1_000_000 });
      const res = await distribute(333_333).expect(201);
      expect(res.body.items.map((i: { jarName: string; amount: number }) => [i.jarName, i.amount])).toEqual([
        ['Thiết yếu', 166_667],
        ['Du lịch', 166_666],
      ]);
      expect(res.body.transactions).toHaveLength(2);
      expect((await readBalances(uid)).wallet).toBe(1_000_000 - 333_333);
    });

    it('not enough money in the wallet: 400 insufficient_balance and NOTHING changes', async () => {
      await savePlan(10_000_000);
      await setBalances(uid, { wallet: 9_999_999 });
      const res = await distribute(10_000_000);
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('insufficient_balance');
      const balances = await readBalances(uid);
      expect(balances.wallet).toBe(9_999_999);
      expect(Object.values(balances.jars).every((b) => b === 0)).toBe(true);
      expect(await count('transactions')).toBe(0);
      expect(await count('notifications')).toBe(0);
    });

    it('no plan → 404 plan_not_found', async () => {
      await setBalances(uid, { wallet: 1_000_000 });
      const res = await distribute(1_000_000);
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('plan_not_found');
    });

    it.each([[0], [-5], [1.5], [MAX_AMOUNT + 1], ['100']])('rejects amount %s with 422', async (amount) => {
      await savePlan(10_000_000);
      expect((await distribute(amount)).status).toBe(422);
    });

    it('401 without a token', async () => {
      expect((await request(app).post('/api/v1/plan/distribute').send({ amount: 1000 })).status).toBe(401);
    });
  });
});
