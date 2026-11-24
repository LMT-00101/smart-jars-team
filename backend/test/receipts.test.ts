import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { MockReceiptOcr } from '../src/services/receipt_ai';
import { fakeClock, fakeImageBase64, readBalances, registerUser, resetEmulators, sampleOcrAnswer, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });
// 21/11/2026 10:00 in Vietnam.
const NOW = new Date('2026-11-21T03:00:00Z');

describe('/api/v1/receipts', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let token: string;
  let uid: string;
  let essentials: string;

  const create = (body: object, t = token) => request(app).post('/api/v1/receipts').set(auth(t)).send(body);
  const list = (query = '', t = token) => request(app).get(`/api/v1/receipts${query}`).set(auth(t));
  const count = async (sub: string) => (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;

  const body = (overrides: object = {}) => ({
    jarId: essentials,
    merchant: 'Highlands Coffee',
    purchasedAt: '2026-11-20',
    total: 95000,
    subtotal: 105000,
    discount: 10000,
    items: [
      { name: 'Phin Sữa Đá', qty: 2, unitPrice: 35000, amount: 70000 },
      { name: 'Bánh mì que', qty: 1, unitPrice: 35000, amount: 35000 },
    ],
    category: 'food',
    note: 'Họp nhóm',
    imageBase64: fakeImageBase64(1000),
    ocrSource: 'gemini',
    rawText: sampleOcrAnswer.rawText,
    ...overrides,
  });

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(NOW);
    app = createApp({ clock, receiptOcr: new MockReceiptOcr(sampleOcrAnswer) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
    const jars = await request(app).get('/api/v1/jars').set(auth(token)).expect(200);
    essentials = (jars.body as { id: string; name: string }[]).find((j) => j.name === 'Thiết yếu')!.id;
    await setBalances(uid, { jars: { [essentials]: 500_000 } });
  });

  describe('POST /receipts', () => {
    it('debits the jar and writes the expense (with order), notification and receipt together', async () => {
      const res = await create(body());

      expect(res.status).toBe(201);
      const { receipt, transaction } = res.body;
      expect(transaction).toMatchObject({
        type: 'expense',
        title: 'Thanh toán Highlands Coffee',
        amount: 95000,
        direction: 'out',
        status: 'success',
        source: { kind: 'jar', id: essentials, label: 'Thiết yếu' },
        target: { kind: 'merchant', id: null, label: 'Highlands Coffee' },
        category: 'food',
        note: 'Họp nhóm',
        receiptId: receipt.id,
        // Noon of 20/11 in Vietnam.
        createdAt: '2026-11-20T05:00:00.000Z',
        order: {
          originalPrice: 105000,
          discount: 10000,
          service: 'Ăn uống',
          orderCode: null,
          description: 'Phin Sữa Đá x2, Bánh mì que x1',
        },
      });
      expect(receipt).toMatchObject({
        merchant: 'Highlands Coffee',
        purchasedAt: '2026-11-20',
        total: 95000,
        jarId: essentials,
        txId: transaction.id,
        ocrSource: 'gemini',
        hasImage: true,
        imageBase64: fakeImageBase64(1000),
      });
      expect((await readBalances(uid)).jars[essentials]).toBe(405_000);
      const notifications = await db.collection(`users/${uid}/notifications`).get();
      expect(notifications.docs.map((d) => d.data())).toMatchObject([
        { title: 'Đã lưu hóa đơn', body: 'Đã chi 95.000 đ từ hũ Thiết yếu tại Highlands Coffee.', txId: transaction.id },
      ]);

      const tx = await request(app).get(`/api/v1/transactions/${transaction.id}`).set(auth(token)).expect(200);
      expect(tx.body.order).toEqual(transaction.order);
      expect(tx.body.receiptId).toBe(receipt.id);
    });

    it("today's receipt keeps the real time; minimal manual receipt", async () => {
      const res = await create({
        jarId: essentials,
        merchant: 'Chợ',
        purchasedAt: '2026-11-21',
        total: 30000,
        category: 'shopping',
        ocrSource: 'manual',
      });
      expect(res.status).toBe(201);
      expect(res.body.transaction.createdAt).toBe(NOW.toISOString());
      expect(res.body.transaction.order).toMatchObject({ originalPrice: 30000, discount: 0, description: null });
      expect(res.body.receipt).toMatchObject({ items: [], hasImage: false, imageBase64: null, rawText: null });
    });

    it('other transactions keep order: null', async () => {
      await setBalances(uid, { wallet: 100_000 });
      const res = await request(app)
        .post('/api/v1/jars/transfers')
        .set(auth(token))
        .send({ from: { kind: 'wallet' }, to: { kind: 'jar', id: essentials }, amount: 1000 });
      expect(res.body.order).toBeNull();
    });

    it('400 insufficient_balance; nothing written', async () => {
      const res = await create(body({ total: 500_001 }));
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('insufficient_balance');
      expect((await readBalances(uid)).jars[essentials]).toBe(500_000);
      expect(await count('transactions')).toBe(0);
      expect(await count('receipts')).toBe(0);
      expect(await count('notifications')).toBe(0);
    });

    it('404 jar_not_found', async () => {
      const res = await create(body({ jarId: 'nope' }));
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('jar_not_found');
    });

    it.each([
      ['future date', { purchasedAt: '2026-11-22' }],
      ['bad date', { purchasedAt: '2026-02-30' }],
      ['discount above subtotal', { subtotal: 1000, discount: 2000 }],
      ['zero total', { total: 0 }],
      ['decimal total', { total: 1000.5 }],
      ['empty merchant', { merchant: '  ' }],
      ['unknown category', { category: 'groceries' }],
      ['unknown ocrSource', { ocrSource: 'tesseract' }],
      ['too many items', { items: Array.from({ length: 51 }, () => ({ name: 'a', qty: 1, amount: 1 })) }],
      ['PNG image', { imageBase64: fakeImageBase64(100, 'png') }],
      ['image too large', { imageBase64: fakeImageBase64(300 * 1024 + 1) }],
      ['raw text too long', { rawText: 'x'.repeat(5001) }],
    ])('422: %s; nothing written', async (_name, overrides) => {
      const res = await create(body(overrides));
      expect(res.status).toBe(422);
      expect(['validation_error', 'image_too_large']).toContain(res.body.error);
      expect(await count('receipts')).toBe(0);
      expect((await readBalances(uid)).jars[essentials]).toBe(500_000);
    });

    it('two concurrent saves never make the jar negative', async () => {
      const results = await Promise.all([create(body({ total: 300_000 })), create(body({ total: 300_000 }))]);
      expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
      expect((await readBalances(uid)).jars[essentials]).toBe(200_000);
      expect(await count('receipts')).toBe(1);
    });
  });

  describe('GET /receipts', () => {
    beforeEach(async () => {
      await setBalances(uid, { jars: { [essentials]: 10_000_000 } });
      // C is saved after B (same purchase day): newer first.
      for (const r of [
        { merchant: 'A', purchasedAt: '2026-11-02', total: 100_000, category: 'food' },
        { merchant: 'B', purchasedAt: '2026-11-15', total: 200_000, category: 'shopping' },
        { merchant: 'C', purchasedAt: '2026-11-15', total: 50_000, category: 'food' },
        { merchant: 'Old', purchasedAt: '2026-10-31', total: 70_000, category: 'food' },
      ]) {
        await create(body(r)).expect(201);
        clock.advance(1000);
      }
    });

    it('lists the current month newest first, with totals per category and no images', async () => {
      const res = await list();
      expect(res.status).toBe(200);
      expect(res.body.month).toBe('2026-11');
      expect(res.body.total).toBe(350_000);
      expect(res.body.byCategory).toEqual({
        food: 150_000,
        transport: 0,
        shopping: 200_000,
        bills: 0,
        entertainment: 0,
        health: 0,
        education: 0,
        other: 0,
      });
      expect(res.body.items.map((r: { merchant: string }) => r.merchant)).toEqual(['C', 'B', 'A']);
      expect(res.body.items[0]).toMatchObject({ hasImage: true, txId: expect.any(String) });
      expect(res.body.items[0].imageBase64).toBeUndefined();
      expect(res.body.items[0].rawText).toBeUndefined();
    });

    it('filters by category (totals stay for the whole month) and by month', async () => {
      const food = await list('?category=food');
      expect(food.body.items.map((r: { merchant: string }) => r.merchant)).toEqual(['C', 'A']);
      expect(food.body.total).toBe(350_000);

      const october = await list('?month=2026-10');
      expect(october.body.items.map((r: { merchant: string }) => r.merchant)).toEqual(['Old']);
    });

    it.each(['?month=2026-13', '?month=11-2026', '?category=groceries'])('422 for %s', async (q) => {
      const res = await list(q);
      expect(res.status).toBe(422);
    });

    it('GET /receipts/{id} returns the image; another user gets 404', async () => {
      const [first] = (await list()).body.items as { id: string }[];
      const res = await request(app).get(`/api/v1/receipts/${first!.id}`).set(auth(token));
      expect(res.status).toBe(200);
      expect(res.body.imageBase64).toBe(fakeImageBase64(1000));
      expect(res.body.rawText).toBe(sampleOcrAnswer.rawText);

      const other = await registerUser(app, '0987654321');
      const theirs = await request(app).get(`/api/v1/receipts/${first!.id}`).set(auth(other.idToken));
      expect(theirs.status).toBe(404);
      expect(theirs.body.error).toBe('receipt_not_found');
      expect((await list('', other.idToken)).body.items).toEqual([]);
    });

    it('401 without a token', async () => {
      expect((await request(app).get('/api/v1/receipts')).status).toBe(401);
    });
  });
});
