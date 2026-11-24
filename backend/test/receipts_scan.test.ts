import request from 'supertest';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { MockReceiptOcr, OcrError } from '../src/services/receipt_ai';
import { SCAN_DAILY_LIMIT, vnDate } from '../src/services/receipt_service';
import { fakeClock, fakeImageBase64, readBalances, registerUser, resetEmulators, sampleOcrAnswer } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('POST /api/v1/receipts/scan', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let ocr: MockReceiptOcr;
  let token: string;
  let uid: string;

  const scan = (body: object, t = token) => request(app).post('/api/v1/receipts/scan').set(auth(t)).send(body);
  const jpeg = (bytes?: number) => ({ imageBase64: fakeImageBase64(bytes), mimeType: 'image/jpeg' });
  /** Moves past the 5-second spacing between scans. */
  const later = () => clock.advance(6_000);

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(new Date('2026-11-21T03:00:00Z'));
    ocr = new MockReceiptOcr(sampleOcrAnswer);
    app = createApp({ clock, receiptOcr: ocr });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
  });

  it('returns the normalized draft and writes no money', async () => {
    const before = await readBalances(uid);
    const res = await scan(jpeg());

    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({
      merchant: 'Highlands Coffee',
      purchasedAt: '2026-11-20',
      total: 95000,
      subtotal: 105000,
      discount: 10000,
      category: 'food',
      ocrSource: 'gemini',
    });
    expect(res.body.items).toHaveLength(2);
    expect(await readBalances(uid)).toEqual(before);
    expect((await db.collection(`users/${uid}/transactions`).count().get()).data().count).toBe(0);
    expect((await db.collection(`users/${uid}/receipts`).count().get()).data().count).toBe(0);
  });

  it('accepts PNG', async () => {
    const res = await scan({ imageBase64: fakeImageBase64(200, 'png'), mimeType: 'image/png' });
    expect(res.status).toBe(200);
  });

  it.each([
    ['missing image', { mimeType: 'image/jpeg' }],
    ['empty image', { imageBase64: '', mimeType: 'image/jpeg' }],
    ['not base64', { imageBase64: '###not-base64###', mimeType: 'image/jpeg' }],
    ['unsupported type', { imageBase64: fakeImageBase64(), mimeType: 'image/gif' }],
    ['PNG bytes sent as JPEG', { imageBase64: fakeImageBase64(200, 'png'), mimeType: 'image/jpeg' }],
    ['text bytes', { imageBase64: Buffer.from('hello world!').toString('base64'), mimeType: 'image/png' }],
    ['extra field', { ...{ imageBase64: fakeImageBase64(), mimeType: 'image/jpeg' }, jarId: 'x' }],
  ])('422 validation_error: %s (no scan counted, OCR not called)', async (_name, body) => {
    const res = await scan(body);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
    expect(ocr.calls).toBe(0);
    expect((await db.doc(`users/${uid}/meta/ocrUsage`).get()).exists).toBe(false);
  });

  it('422 image_too_large above 4 MB (body accepted up to 6 MB)', async () => {
    const res = await scan(jpeg(4 * 1024 * 1024 + 1));
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('image_too_large');
    expect(ocr.calls).toBe(0);
  });

  it('413 when the body is above 6 MB', async () => {
    const res = await scan(jpeg(5 * 1024 * 1024));
    expect(res.status).toBe(413);
  });

  it.each([
    ['unreadable', 422, 'receipt_unreadable'],
    ['quota', 503, 'ocr_quota_exceeded'],
    ['unavailable', 503, 'ocr_unavailable'],
    ['timeout', 504, 'ocr_timeout'],
  ] as const)('OCR failure %s → %i %s', async (reason, status, code) => {
    ocr.result = new OcrError(reason, 'x');
    const res = await scan(jpeg());
    expect(res.status).toBe(status);
    expect(res.body.error).toBe(code);
    expect(res.body.message).not.toContain('x'.repeat(2));
  });

  it('a receipt the model says is not one → 422 receipt_unreadable', async () => {
    ocr.result = { ...sampleOcrAnswer, isReceipt: false };
    const res = await scan(jpeg());
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('receipt_unreadable');
  });

  it('without GEMINI_API_KEY the default OCR answers 503 ocr_unavailable', async () => {
    const plain = createApp({ clock });
    const res = await request(plain).post('/api/v1/receipts/scan').set(auth(token)).send(jpeg());
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('ocr_unavailable');
  });

  it('429 ocr_rate_limited within 5 seconds, with Retry-After', async () => {
    expect((await scan(jpeg())).status).toBe(200);
    clock.advance(2_000);
    const res = await scan(jpeg());
    expect(res.status).toBe(429);
    expect(res.body.error).toBe('ocr_rate_limited');
    expect(res.headers['retry-after']).toBe('3');
    expect(ocr.calls).toBe(1);

    clock.advance(3_000);
    expect((await scan(jpeg())).status).toBe(200);
  });

  it(`at most ${SCAN_DAILY_LIMIT} scans per Vietnam day, then allowed again the next day`, async () => {
    // Start of the day: 21/11 00:00 in Vietnam = 20/11 17:00 UTC.
    clock.advance(-10 * 60 * 60 * 1000);
    await db.doc(`users/${uid}/meta/ocrUsage`).set({ day: vnDate(clock()), count: SCAN_DAILY_LIMIT - 1 });
    expect((await scan(jpeg())).status).toBe(200);
    later();
    const res = await scan(jpeg());
    expect(res.status).toBe(429);
    expect(res.body.error).toBe('ocr_rate_limited');
    expect(Number(res.headers['retry-after'])).toBeGreaterThan(60);

    clock.advance(24 * 60 * 60 * 1000);
    expect((await scan(jpeg())).status).toBe(200);
    expect((await db.doc(`users/${uid}/meta/ocrUsage`).get()).get('count')).toBe(1);
  });

  it('failed OCR calls still count (they use the Gemini quota)', async () => {
    ocr.result = new OcrError('unavailable', 'x');
    await scan(jpeg());
    expect((await db.doc(`users/${uid}/meta/ocrUsage`).get()).get('count')).toBe(1);
  });

  it('never logs the image', async () => {
    const spies = (['log', 'warn', 'error', 'info'] as const).map((m) =>
      vi.spyOn(console, m).mockImplementation(() => {}),
    );
    const image = fakeImageBase64(300);
    ocr.result = new OcrError('unavailable', 'x');
    await scan({ imageBase64: image, mimeType: 'image/jpeg' });
    for (const spy of spies) {
      for (const args of spy.mock.calls) expect(JSON.stringify(args)).not.toContain(image.slice(0, 40));
      spy.mockRestore();
    }
  });

  it('401 without a token', async () => {
    expect((await request(app).post('/api/v1/receipts/scan').send(jpeg())).status).toBe(401);
  });
});
