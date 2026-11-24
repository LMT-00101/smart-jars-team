import { ApiError } from '@google/genai';
import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  MockReceiptOcr,
  normalizeOcrOutput,
  OCR_JSON_SCHEMA,
  OcrError,
  toIsoDate,
  toMoney,
  toOcrError,
} from '../src/services/receipt_ai';
import { sampleOcrAnswer } from './helpers';

describe('toMoney', () => {
  it('reads numbers and Vietnamese formatted strings as whole dong', () => {
    expect(toMoney(95000)).toBe(95000);
    expect(toMoney(1250000.4)).toBe(1250000);
    expect(toMoney('120.000')).toBe(120000);
    expect(toMoney('1,250,000 đ')).toBe(1250000);
    expect(toMoney('35.000đ')).toBe(35000);
  });

  it('rejects missing, negative or absurd values', () => {
    expect(toMoney(null)).toBeNull();
    expect(toMoney(undefined)).toBeNull();
    expect(toMoney('abc')).toBeNull();
    expect(toMoney(-5000)).toBeNull();
    expect(toMoney('-5.000')).toBeNull();
    expect(toMoney(Number.NaN)).toBeNull();
    expect(toMoney(1e16)).toBeNull();
  });
});

describe('toIsoDate', () => {
  it('keeps real YYYY-MM-DD dates only', () => {
    expect(toIsoDate('2026-11-20')).toBe('2026-11-20');
    expect(toIsoDate(' 2026-02-28 ')).toBe('2026-02-28');
    expect(toIsoDate('2026-02-30')).toBeNull();
    expect(toIsoDate('20/11/2026')).toBeNull();
    expect(toIsoDate('1999-01-01')).toBeNull();
    expect(toIsoDate(null)).toBeNull();
  });
});

describe('normalizeOcrOutput', () => {
  it('returns a clean draft', () => {
    expect(normalizeOcrOutput(sampleOcrAnswer)).toEqual({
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
      rawText: sampleOcrAnswer.rawText,
      ocrSource: 'gemini',
    });
  });

  it('fixes strings, negative numbers, missing fields and unknown categories', () => {
    const draft = normalizeOcrOutput({
      isReceipt: true,
      merchant: '  Circle   K  ',
      purchasedAt: '21/11/2026',
      total: '45.000',
      subtotal: null,
      discount: -1000,
      items: [
        { name: 'Nước suối', qty: '2', unitPrice: '10.000', amount: null },
        { name: '   ', qty: 1, unitPrice: 1000, amount: 1000 },
        { name: 'Snack', qty: 0, unitPrice: null, amount: '25.000' },
      ],
      category: 'groceries',
    });
    expect(draft).toMatchObject({
      merchant: 'Circle K',
      purchasedAt: null,
      total: 45000,
      subtotal: null,
      discount: null,
      category: 'other',
      rawText: '',
      items: [
        { name: 'Nước suối', qty: 2, unitPrice: 10000, amount: 20000 },
        { name: 'Snack', qty: 1, unitPrice: null, amount: 25000 },
      ],
    });
  });

  it('computes a missing total from subtotal − discount, else from the items', () => {
    expect(normalizeOcrOutput({ ...sampleOcrAnswer, total: null }).total).toBe(95000);
    expect(
      normalizeOcrOutput({ ...sampleOcrAnswer, total: null, subtotal: null, discount: null }).total,
    ).toBe(105000);
  });

  it('keeps at most 50 items and 5000 characters of text', () => {
    const items = Array.from({ length: 80 }, (_, i) => ({ name: `Món ${i}`, qty: 1, unitPrice: 1000, amount: 1000 }));
    const draft = normalizeOcrOutput({ ...sampleOcrAnswer, items, rawText: 'x'.repeat(9000) });
    expect(draft.items).toHaveLength(50);
    expect(draft.rawText).toHaveLength(5000);
  });

  it('not a receipt / nothing readable → unreadable', () => {
    expect(() => normalizeOcrOutput({ ...sampleOcrAnswer, isReceipt: false })).toThrow(
      expect.objectContaining({ reason: 'unreadable' }),
    );
    expect(() =>
      normalizeOcrOutput({ isReceipt: true, merchant: null, total: null, items: [], category: 'other', rawText: '' }),
    ).toThrow(expect.objectContaining({ reason: 'unreadable' }));
  });

  it('an answer of the wrong shape → unavailable', () => {
    expect(() => normalizeOcrOutput('hello')).toThrow(expect.objectContaining({ reason: 'unavailable' }));
    expect(() => normalizeOcrOutput({ ...sampleOcrAnswer, items: 'x' })).toThrow(
      expect.objectContaining({ reason: 'unavailable' }),
    );
  });
});

describe('OCR_JSON_SCHEMA', () => {
  it('is a plain JSON Schema object with the requested fields', () => {
    const schema = OCR_JSON_SCHEMA as { type: string; properties: Record<string, unknown>; required: string[] };
    expect(schema.type).toBe('object');
    expect(Object.keys(schema.properties)).toEqual(
      expect.arrayContaining(['isReceipt', 'merchant', 'purchasedAt', 'total', 'items', 'category', 'rawText']),
    );
    expect(JSON.stringify(schema)).toContain('"food"');
  });
});

describe('toOcrError', () => {
  afterEach(() => vi.restoreAllMocks());

  it('maps quota, timeout and other failures and logs only status/reason', () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
    expect(toOcrError(new ApiError({ message: 'quota', status: 429 }), false).reason).toBe('quota');
    expect(toOcrError(new ApiError({ message: 'RESOURCE_EXHAUSTED', status: 400 }), false).reason).toBe('quota');
    expect(toOcrError(new ApiError({ message: 'boom', status: 500 }), false).reason).toBe('unavailable');
    expect(toOcrError(new Error('aborted'), true).reason).toBe('timeout');
    const abort = new Error('x');
    abort.name = 'AbortError';
    expect(toOcrError(abort, false).reason).toBe('timeout');
    const existing = new OcrError('unreadable', 'x');
    expect(toOcrError(existing, false)).toBe(existing);

    for (const [line] of warn.mock.calls) {
      expect(String(line)).toMatch(/^\[receipt_ai\] Gemini call failed: status=\S+ reason=\w+$/);
    }
  });
});

describe('MockReceiptOcr', () => {
  it('normalizes its answer or rejects with its error, counting calls', async () => {
    const ok = new MockReceiptOcr(sampleOcrAnswer);
    await expect(ok.extract()).resolves.toMatchObject({ merchant: 'Highlands Coffee' });
    const failing = new MockReceiptOcr(new OcrError('quota', 'x'));
    await expect(failing.extract()).rejects.toMatchObject({ reason: 'quota' });
    expect(ok.calls + failing.calls).toBe(2);
  });
});
