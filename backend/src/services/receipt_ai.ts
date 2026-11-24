/**
 * Reading receipts from photos. `ReceiptOcr` is the seam: `GeminiReceiptOcr` calls the Gemini Developer API,
 * tests inject `MockReceiptOcr` (no network). Whatever the model answers is normalized here into a
 * `ReceiptDraft` (integer VND, YYYY-MM-DD dates, one of the expense categories) before reaching the API.
 *
 * Privacy: images and recognized text are never logged; failures log only a status and a reason.
 */
import { ApiError, GoogleGenAI } from '@google/genai';
import { z } from 'zod';
import { EXPENSE_CATEGORIES, type ExpenseCategory } from './expense_service';
import { MAX_AMOUNT } from './money';

/** Gemini model used to read receipts (override with the GEMINI_MODEL environment variable). */
export const RECEIPT_MODEL = 'gemini-3.5-flash-lite';
/** Give up on Gemini after this long (the app then falls back to on-device OCR). */
export const OCR_TIMEOUT_MS = 30_000;
export const MAX_RECEIPT_ITEMS = 50;
export const MAX_RAW_TEXT = 5000;
const MAX_MERCHANT = 100;
const MAX_ITEM_NAME = 100;

export type ReceiptImageType = 'image/jpeg' | 'image/png';

export interface ReceiptImage {
  data: Buffer;
  mimeType: ReceiptImageType;
}

export interface ReceiptItem {
  name: string;
  qty: number;
  unitPrice: number | null;
  amount: number;
}

/** What the scan endpoint returns; the user reviews and edits it before saving. */
export interface ReceiptDraft {
  merchant: string | null;
  /** YYYY-MM-DD as printed on the receipt. */
  purchasedAt: string | null;
  total: number | null;
  subtotal: number | null;
  discount: number | null;
  items: ReceiptItem[];
  category: ExpenseCategory;
  rawText: string;
  ocrSource: 'gemini';
}

/** quota: Gemini limit reached; unavailable: error / bad answer / not configured; unreadable: not a receipt. */
export type OcrFailure = 'quota' | 'unavailable' | 'timeout' | 'unreadable';

export class OcrError extends Error {
  constructor(
    public readonly reason: OcrFailure,
    message: string,
  ) {
    super(message);
    this.name = 'OcrError';
  }
}

export interface ReceiptOcr {
  extract(image: ReceiptImage): Promise<ReceiptDraft>;
}

/**
 * Shape requested from the model (sent as JSON Schema). Money is a plain number of dong; the model is
 * asked not to use thousand separators, but `normalizeOcrOutput` still accepts strings like "120.000".
 */
export const ocrOutputSchema = z.object({
  isReceipt: z.boolean().describe('false when the image is not a shop receipt / invoice or cannot be read'),
  merchant: z.string().nullable().describe('Shop or company name'),
  purchasedAt: z.string().nullable().describe('Purchase date, format YYYY-MM-DD'),
  total: z.number().nullable().describe('Amount paid in VND, integer, no separators'),
  subtotal: z.number().nullable().describe('Total before discount in VND'),
  discount: z.number().nullable().describe('Total discount in VND (positive number)'),
  items: z
    .array(
      z.object({
        name: z.string(),
        qty: z.number().nullable(),
        unitPrice: z.number().nullable(),
        amount: z.number().nullable(),
      }),
    )
    .describe('Purchased lines'),
  category: z.enum(EXPENSE_CATEGORIES).describe('Best matching spending category'),
  rawText: z.string().describe('All text read on the receipt, line by line'),
});

/** JSON Schema of `ocrOutputSchema`, passed to Gemini as `responseJsonSchema`. */
export const OCR_JSON_SCHEMA = z.toJSONSchema(ocrOutputSchema, { target: 'draft-2020-12' });

const PROMPT = [
  'Bạn đọc ảnh hóa đơn mua hàng ở Việt Nam và trả về JSON đúng schema.',
  '- Tiền là số nguyên đồng (VND), không có dấu chấm/phẩy phân cách nghìn: "120.000đ" → 120000.',
  '- purchasedAt dạng YYYY-MM-DD (hóa đơn Việt Nam thường ghi ngày/tháng/năm). Không thấy ngày → null.',
  '- total là số tiền phải trả cuối cùng; subtotal là tổng trước giảm giá; discount là tổng giảm giá (số dương).',
  '- category chọn 1: food (ăn uống), transport (di chuyển, xăng), shopping (mua sắm, siêu thị), bills (điện, nước,',
  '  internet), entertainment (giải trí), health (thuốc, khám bệnh), education (sách, học phí), other.',
  '- Không đọc được hoặc ảnh không phải hóa đơn → isReceipt=false, các trường khác null/rỗng.',
  '- Không bịa thông tin không có trên ảnh.',
].join('\n');

// Lenient parsing of the model answer: money may come as a number or a formatted string.
const moneyLike = z.union([z.number(), z.string()]).nullable().optional();
const lenientOutputSchema = z.object({
  isReceipt: z.boolean().optional(),
  merchant: z.string().nullable().optional(),
  purchasedAt: z.string().nullable().optional(),
  total: moneyLike,
  subtotal: moneyLike,
  discount: moneyLike,
  items: z
    .array(
      z.object({
        name: z.string().nullable().optional(),
        qty: moneyLike,
        unitPrice: moneyLike,
        amount: moneyLike,
      }),
    )
    .nullable()
    .optional(),
  category: z.string().nullable().optional(),
  rawText: z.string().nullable().optional(),
});

/** Whole dong from a number or a string like "120.000 đ"; null when missing, negative or absurd. */
export function toMoney(value: unknown): number | null {
  let n: number;
  if (typeof value === 'number') {
    n = value;
  } else if (typeof value === 'string') {
    const digits = value.replace(/[^\d-]/g, '');
    if (!/^-?\d+$/.test(digits)) return null;
    n = Number(digits);
  } else {
    return null;
  }
  if (!Number.isFinite(n)) return null;
  const rounded = Math.round(n);
  return rounded >= 0 && rounded <= MAX_AMOUNT ? rounded : null;
}

/** `YYYY-MM-DD` of a real calendar date, else null. */
export function toIsoDate(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value.trim());
  if (!m) return null;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const date = new Date(Date.UTC(y, mo - 1, d));
  const valid = date.getUTCFullYear() === y && date.getUTCMonth() === mo - 1 && date.getUTCDate() === d;
  return valid && y >= 2000 ? `${m[1]}-${m[2]}-${m[3]}` : null;
}

const trimTo = (value: unknown, max: number): string | null => {
  if (typeof value !== 'string') return null;
  const text = value.replace(/\s+/g, ' ').trim().slice(0, max);
  return text.length > 0 ? text : null;
};

/** Turns the model answer into a `ReceiptDraft`; throws `OcrError` when it is unusable or not a receipt. */
export function normalizeOcrOutput(raw: unknown): ReceiptDraft {
  const parsed = lenientOutputSchema.safeParse(raw);
  if (!parsed.success) throw new OcrError('unavailable', 'OCR answer does not match the schema');
  const out = parsed.data;

  const items: ReceiptItem[] = [];
  for (const item of out.items ?? []) {
    const name = trimTo(item.name, MAX_ITEM_NAME);
    if (!name) continue;
    const qty = Math.max(1, toMoney(item.qty) ?? 1);
    const unitPrice = toMoney(item.unitPrice);
    const amount = toMoney(item.amount) ?? (unitPrice !== null ? unitPrice * qty : 0);
    items.push({ name, qty, unitPrice, amount: Math.min(amount, MAX_AMOUNT) });
    if (items.length >= MAX_RECEIPT_ITEMS) break;
  }

  const subtotal = toMoney(out.subtotal) || null;
  const discount = toMoney(out.discount) || null;
  const itemsSum = items.reduce((sum, i) => sum + i.amount, 0);
  let total = toMoney(out.total) || null;
  if (total === null && subtotal !== null) total = Math.max(subtotal - (discount ?? 0), 0) || null;
  if (total === null && itemsSum > 0) total = itemsSum;

  const merchant = trimTo(out.merchant, MAX_MERCHANT);
  if (out.isReceipt === false || (total === null && merchant === null && items.length === 0)) {
    throw new OcrError('unreadable', 'The image is not a readable receipt');
  }

  const category = (EXPENSE_CATEGORIES as readonly string[]).includes(out.category ?? '')
    ? (out.category as ExpenseCategory)
    : 'other';

  return {
    merchant,
    purchasedAt: toIsoDate(out.purchasedAt),
    total,
    subtotal,
    discount,
    items,
    category,
    rawText: (out.rawText ?? '').slice(0, MAX_RAW_TEXT),
    ocrSource: 'gemini',
  };
}

/** Maps anything thrown while calling Gemini to an `OcrError` (logs status/reason only). */
export function toOcrError(err: unknown, timedOut: boolean): OcrError {
  if (err instanceof OcrError) return err;
  let reason: OcrFailure = 'unavailable';
  let status: number | string = 'none';
  if (timedOut || (err instanceof Error && (err.name === 'AbortError' || err.name === 'TimeoutError'))) {
    reason = 'timeout';
  } else if (err instanceof ApiError) {
    status = err.status;
    if (err.status === 429 || /RESOURCE_EXHAUSTED/i.test(err.message)) reason = 'quota';
  }
  console.warn(`[receipt_ai] Gemini call failed: status=${status} reason=${reason}`);
  return new OcrError(reason, `Gemini call failed (${reason})`);
}

export class GeminiReceiptOcr implements ReceiptOcr {
  private readonly ai: GoogleGenAI;

  constructor(
    apiKey: string,
    private readonly model: string = RECEIPT_MODEL,
    private readonly timeoutMs: number = OCR_TIMEOUT_MS,
  ) {
    this.ai = new GoogleGenAI({ apiKey });
  }

  async extract(image: ReceiptImage): Promise<ReceiptDraft> {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.timeoutMs);
    try {
      const response = await this.ai.models.generateContent({
        model: this.model,
        contents: [
          {
            role: 'user',
            parts: [
              { inlineData: { mimeType: image.mimeType, data: image.data.toString('base64') } },
              { text: PROMPT },
            ],
          },
        ],
        config: {
          responseMimeType: 'application/json',
          responseJsonSchema: OCR_JSON_SCHEMA,
          temperature: 0,
          abortSignal: controller.signal,
          // No automatic retries: each attempt counts against the free quota.
          httpOptions: { timeout: this.timeoutMs, retryOptions: { attempts: 1 } },
        },
      });
      const text = response.text;
      if (!text) throw new OcrError('unavailable', 'Gemini returned no text');
      let json: unknown;
      try {
        json = JSON.parse(text);
      } catch {
        throw new OcrError('unavailable', 'Gemini returned invalid JSON');
      }
      return normalizeOcrOutput(json);
    } catch (err) {
      throw toOcrError(err, controller.signal.aborted);
    } finally {
      clearTimeout(timer);
    }
  }
}

/** Used when GEMINI_API_KEY is not set: every scan answers 503 `ocr_unavailable`. */
export class UnconfiguredReceiptOcr implements ReceiptOcr {
  extract(): Promise<ReceiptDraft> {
    return Promise.reject(new OcrError('unavailable', 'GEMINI_API_KEY is not configured'));
  }
}

/**
 * Fake OCR for tests and offline demos: answers `result` (a raw model-like answer that goes through
 * `normalizeOcrOutput`, or an `OcrError` to throw). `calls` counts the requests.
 */
export class MockReceiptOcr implements ReceiptOcr {
  calls = 0;

  constructor(public result: unknown | OcrError) {}

  extract(): Promise<ReceiptDraft> {
    this.calls++;
    if (this.result instanceof OcrError) return Promise.reject(this.result);
    try {
      return Promise.resolve(normalizeOcrOutput(this.result));
    } catch (err) {
      return Promise.reject(err);
    }
  }
}
