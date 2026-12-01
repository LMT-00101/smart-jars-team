/**
 * Receipts: scan a photo (read only, through `ReceiptOcr`), then save the reviewed receipt as an expense.
 *
 * - Scan never writes money. It is rate limited per user (protects the free Gemini quota) with a counter in
 *   `users/{uid}/meta/ocrUsage`, so the limit survives server restarts.
 * - Save = ONE Firestore transaction: jar debited + `expense` transaction with `order` + notification + receipt.
 * - Images and recognized text are never logged.
 */
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import {
  AppError,
  InsufficientBalanceError,
  NotFoundError,
  TooManyRequestsError,
  ValidationError,
} from '../errors';
import { applyBudgetSpend, readBudgetForSpend } from './budget_service';
import { EXPENSE_CATEGORIES, EXPENSE_CATEGORY_LABELS, type ExpenseCategory } from './expense_service';
import {
  docIdSchema,
  jarsCol,
  noteSchema,
  receiptsCol,
  userDoc,
  writeTransactionAndNotification,
  type TransactionDto,
} from './ledger';
import { amountSchema, formatVnd, MAX_AMOUNT } from './money';
import {
  MAX_RAW_TEXT,
  MAX_RECEIPT_ITEMS,
  OcrError,
  type ReceiptDraft,
  type ReceiptImageType,
  type ReceiptItem,
  type ReceiptOcr,
} from './receipt_ai';
import { toIso } from './timestamps';
import { currentMonth } from './transaction_query_service';

/** Largest photo accepted by the scan (after base64 decoding). */
export const MAX_SCAN_IMAGE_BYTES = 4 * 1024 * 1024;
/** Largest image stored with a receipt (the app sends a ≤ 600 px JPEG); keeps the document far below 1 MiB. */
export const MAX_STORED_IMAGE_BYTES = 300 * 1024;
/** Scan rate limits per user: one scan every 5 seconds, 30 per day (Vietnam date). */
export const SCAN_MIN_INTERVAL_MS = 5_000;
export const SCAN_DAILY_LIMIT = 30;

const VN_OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

/** `YYYY-MM-DD` of `now` in Vietnam. */
export const vnDate = (now: Date) => new Date(now.getTime() + VN_OFFSET_MS).toISOString().slice(0, 10);

// ---------------------------------------------------------------------------------------------- images

const SIGNATURES: Record<ReceiptImageType, number[]> = {
  'image/jpeg': [0xff, 0xd8, 0xff],
  'image/png': [0x89, 0x50, 0x4e, 0x47],
};

const imageTooLarge = (max: number) =>
  new AppError(422, 'image_too_large', `Image must be at most ${Math.round(max / 1024)} KB`);

/** Decodes a base64 image, checking size and that the bytes really are `mimeType` (422 otherwise). */
export function decodeImage(base64: string, mimeType: ReceiptImageType, maxBytes: number): Buffer {
  const clean = base64.replace(/\s+/g, '');
  if (clean.length === 0 || clean.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) {
    throw new ValidationError('imageBase64: not valid base64');
  }
  // Checked before decoding so a huge string is not turned into a huge buffer.
  if ((clean.length / 4) * 3 - (clean.match(/=+$/)?.[0].length ?? 0) > maxBytes) throw imageTooLarge(maxBytes);
  const data = Buffer.from(clean, 'base64');
  const signature = SIGNATURES[mimeType];
  if (data.length < signature.length || signature.some((byte, i) => data[i] !== byte)) {
    throw new ValidationError(`imageBase64: not a ${mimeType === 'image/png' ? 'PNG' : 'JPEG'} image`);
  }
  return data;
}

// ---------------------------------------------------------------------------------------------- scan

export const scanSchema = z.strictObject({
  imageBase64: z.string().min(1),
  mimeType: z.enum(['image/jpeg', 'image/png']),
});
export type ScanInput = z.infer<typeof scanSchema>;

const ocrUsageDoc = (uid: string) => userDoc(uid).collection('meta').doc('ocrUsage');

/** Counts one scan for `uid`, or throws 429 `ocr_rate_limited` (with Retry-After). */
async function takeScanSlot(uid: string, now: Date): Promise<void> {
  const ref = ocrUsageDoc(uid);
  const today = vnDate(now);
  await db.runTransaction(async (tx) => {
    const [userSnap, usageSnap] = await tx.getAll(userDoc(uid), ref);
    if (!userSnap?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    const lastAt = usageSnap?.get('lastAt') as Timestamp | undefined;
    const sameDay = usageSnap?.get('day') === today;
    const count = sameDay ? Number(usageSnap?.get('count') ?? 0) : 0;

    if (lastAt) {
      const waitMs = lastAt.toMillis() + SCAN_MIN_INTERVAL_MS - now.getTime();
      if (waitMs > 0) {
        throw new TooManyRequestsError('ocr_rate_limited', 'Please wait before scanning again', Math.ceil(waitMs / 1000));
      }
    }
    if (count >= SCAN_DAILY_LIMIT) {
      const nextVnMidnight = Date.parse(`${today}T00:00:00Z`) - VN_OFFSET_MS + DAY_MS;
      throw new TooManyRequestsError(
        'ocr_rate_limited',
        `At most ${SCAN_DAILY_LIMIT} scans per day`,
        Math.ceil((nextVnMidnight - now.getTime()) / 1000),
      );
    }
    tx.set(ref, { day: today, count: count + 1, lastAt: Timestamp.fromDate(now) });
  });
}

const OCR_HTTP: Record<OcrError['reason'], () => AppError> = {
  unreadable: () => new AppError(422, 'receipt_unreadable', 'Could not read a receipt in this image'),
  quota: () => new AppError(503, 'ocr_quota_exceeded', 'The receipt reader has reached its usage limit'),
  unavailable: () => new AppError(503, 'ocr_unavailable', 'The receipt reader is unavailable'),
  timeout: () => new AppError(504, 'ocr_timeout', 'The receipt reader took too long'),
};

/** Reads a receipt photo. Writes nothing except the rate-limit counter. */
export async function scanReceipt(uid: string, input: ScanInput, ocr: ReceiptOcr, now: Date): Promise<ReceiptDraft> {
  // Invalid images are refused before counting a scan.
  const data = decodeImage(input.imageBase64, input.mimeType, MAX_SCAN_IMAGE_BYTES);
  await takeScanSlot(uid, now);
  try {
    return await ocr.extract({ data, mimeType: input.mimeType });
  } catch (err) {
    if (err instanceof OcrError) throw OCR_HTTP[err.reason]();
    throw OCR_HTTP.unavailable();
  }
}

// ---------------------------------------------------------------------------------------------- save

const isoDateSchema = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/, 'must be YYYY-MM-DD')
  .refine((s) => {
    const d = new Date(`${s}T00:00:00Z`);
    return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
  }, 'not a valid date');

const itemSchema = z.strictObject({
  name: z.string().trim().min(1).max(100),
  qty: z.number().int().min(1).max(100_000),
  unitPrice: z.number().int().min(0).max(MAX_AMOUNT).nullable().optional(),
  amount: z.number().int().min(0).max(MAX_AMOUNT),
});

export const createReceiptSchema = z
  .strictObject({
    jarId: docIdSchema,
    merchant: z.string().trim().min(1).max(100),
    purchasedAt: isoDateSchema,
    total: amountSchema,
    subtotal: amountSchema.optional(),
    discount: z.number().int().min(0).max(MAX_AMOUNT).optional(),
    items: z.array(itemSchema).max(MAX_RECEIPT_ITEMS).default([]),
    category: z.enum(EXPENSE_CATEGORIES),
    note: noteSchema,
    /** JPEG, ≤ 600 px, compressed by the app. */
    imageBase64: z.string().min(1).optional(),
    ocrSource: z.enum(['gemini', 'mlkit', 'manual']),
    rawText: z.string().max(MAX_RAW_TEXT).optional(),
  })
  .refine((r) => r.discount === undefined || r.subtotal === undefined || r.discount <= r.subtotal, {
    message: 'must not exceed subtotal',
    path: ['discount'],
  });
export type CreateReceiptInput = z.infer<typeof createReceiptSchema>;

export interface ReceiptSummary {
  id: string;
  merchant: string;
  purchasedAt: string;
  total: number;
  subtotal: number | null;
  discount: number | null;
  items: ReceiptItem[];
  category: ExpenseCategory;
  jarId: string;
  txId: string;
  ocrSource: string;
  note: string | null;
  hasImage: boolean;
  createdAt: string | null;
}

export interface Receipt extends ReceiptSummary {
  imageBase64: string | null;
  rawText: string | null;
}

function toSummary(id: string, data: DocumentData, hasImage: boolean): ReceiptSummary {
  return {
    id,
    merchant: String(data.merchant ?? ''),
    purchasedAt: String(data.purchasedAt ?? ''),
    total: Number(data.total ?? 0),
    subtotal: (data.subtotal as number | null | undefined) ?? null,
    discount: (data.discount as number | null | undefined) ?? null,
    items: (data.items as ReceiptItem[] | undefined) ?? [],
    category: (data.category as ExpenseCategory | undefined) ?? 'other',
    jarId: String(data.jarId ?? ''),
    txId: String(data.txId ?? ''),
    ocrSource: String(data.ocrSource ?? 'manual'),
    note: (data.note as string | null | undefined) ?? null,
    hasImage,
    createdAt: toIso(data.createdAt),
  };
}

function toReceipt(id: string, data: DocumentData): Receipt {
  const imageBase64 = (data.imageBase64 as string | null | undefined) ?? null;
  return {
    ...toSummary(id, data, imageBase64 !== null),
    imageBase64,
    rawText: (data.rawText as string | null | undefined) ?? null,
  };
}

/** Short description of the lines for the transaction `order` ("Cà phê x2, Bánh mì x1"). */
function describeItems(items: ReceiptItem[]): string | null {
  if (items.length === 0) return null;
  const text = items.map((i) => `${i.name} x${i.qty}`).join(', ');
  return text.length > 200 ? `${text.slice(0, 199)}…` : text;
}

/**
 * Saves a reviewed receipt in ONE Firestore transaction: debits the jar, writes the `expense` transaction
 * (with `order` and `receiptId`, dated on the receipt day) and its notification, and the receipt (with `txId`).
 * The jar is debited now even for an old receipt, so totals of that past month change.
 */
export async function createReceipt(
  uid: string,
  input: CreateReceiptInput,
  now: Date,
): Promise<{ receipt: Receipt; transaction: TransactionDto }> {
  const today = vnDate(now);
  if (input.purchasedAt > today) throw new ValidationError('purchasedAt: must not be in the future');
  // Noon Vietnam time of the receipt day; today's receipts keep the real time.
  const spentAt =
    input.purchasedAt === today ? now : new Date(Date.parse(`${input.purchasedAt}T12:00:00Z`) - VN_OFFSET_MS);
  const image = input.imageBase64 ? decodeImage(input.imageBase64, 'image/jpeg', MAX_STORED_IMAGE_BYTES) : null;

  const userRef = userDoc(uid);
  const jarRef = jarsCol(uid).doc(input.jarId);
  const receiptRef = receiptsCol(uid).doc();
  const categoryLabel = EXPENSE_CATEGORY_LABELS[input.category];
  const items: ReceiptItem[] = input.items.map((i) => ({ ...i, unitPrice: i.unitPrice ?? null }));

  return db.runTransaction(async (tx) => {
    const [userSnap, jarSnap] = await tx.getAll(userRef, jarRef);
    if (!userSnap?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    if (!jarSnap?.exists) throw new NotFoundError('jar_not_found', 'Jar not found');

    const balance = Number(jarSnap.get('balance') ?? 0);
    if (balance < input.total) throw new InsufficientBalanceError();
    const jarName = String(jarSnap.get('name') ?? '');
    const budget = await readBudgetForSpend(tx, uid, input.jarId, jarName, spentAt);
    tx.update(jarRef, { balance: balance - input.total });

    const transaction = writeTransactionAndNotification(
      tx,
      uid,
      now,
      {
        type: 'expense',
        title: `Thanh toán ${input.merchant}`,
        amount: input.total,
        direction: 'out',
        status: 'success',
        source: { kind: 'jar', id: input.jarId, label: jarName },
        target: { kind: 'merchant', id: null, label: input.merchant },
        category: input.category,
        note: input.note,
        receiptId: receiptRef.id,
        order: {
          originalPrice: input.subtotal ?? input.total + (input.discount ?? 0),
          discount: input.discount ?? 0,
          service: categoryLabel,
          orderCode: null,
          description: describeItems(items),
        },
        createdAt: spentAt,
      },
      {
        title: 'Đã lưu hóa đơn',
        body: `Đã chi ${formatVnd(input.total)} từ hũ ${jarName} tại ${input.merchant}.`,
      },
    );

    const data = {
      merchant: input.merchant,
      purchasedAt: input.purchasedAt,
      total: input.total,
      subtotal: input.subtotal ?? null,
      discount: input.discount ?? null,
      items,
      category: input.category,
      jarId: input.jarId,
      txId: transaction.id,
      imageBase64: image ? image.toString('base64') : null,
      // Lets the month list (which never downloads images) know whether there is one.
      hasImage: image !== null,
      ocrSource: input.ocrSource,
      rawText: input.rawText ?? null,
      note: input.note ?? null,
      createdAt: Timestamp.fromDate(now),
    };
    tx.create(receiptRef, data);
    applyBudgetSpend(tx, uid, budget, input.total, now, transaction.id);
    return { receipt: toReceipt(receiptRef.id, data), transaction };
  });
}

// ---------------------------------------------------------------------------------------------- read

export const listReceiptsQuerySchema = z.strictObject({
  month: z
    .string()
    .regex(/^\d{4}-(0[1-9]|1[0-2])$/, 'month must be YYYY-MM')
    .optional(),
  category: z.enum(EXPENSE_CATEGORIES).optional(),
});
export type ListReceiptsQuery = z.infer<typeof listReceiptsQuerySchema>;

export interface ReceiptList {
  month: string;
  /** Total of the month (all categories). */
  total: number;
  /** Total of the month per category (all 8 categories, 0 when none). */
  byCategory: Record<ExpenseCategory, number>;
  /** Newest first; filtered by `category` when given. Without images. */
  items: ReceiptSummary[];
}

/** Receipts of a month (by purchase date, Vietnam calendar), default the current month. */
export async function listReceipts(uid: string, query: ListReceiptsQuery, now: Date): Promise<ReceiptList> {
  const month = query.month ?? currentMonth(now);
  const [userSnap, snap] = await Promise.all([
    userDoc(uid).get(),
    // Single-field range on purchasedAt: no composite index. Images are not downloaded.
    receiptsCol(uid)
      .where('purchasedAt', '>=', `${month}-01`)
      .where('purchasedAt', '<=', `${month}-31`)
      .select(
        'merchant',
        'purchasedAt',
        'total',
        'subtotal',
        'discount',
        'items',
        'category',
        'jarId',
        'txId',
        'ocrSource',
        'note',
        'createdAt',
        'hasImage',
      )
      .get(),
  ]);
  if (!userSnap.exists) throw new NotFoundError('user_not_found', 'User profile not found');

  const all = snap.docs
    .map((d) => toSummary(d.id, d.data(), Boolean(d.get('hasImage'))))
    .sort((a, b) =>
      a.purchasedAt === b.purchasedAt
        ? (b.createdAt ?? '').localeCompare(a.createdAt ?? '')
        : b.purchasedAt.localeCompare(a.purchasedAt),
    );
  const byCategory = Object.fromEntries(EXPENSE_CATEGORIES.map((c) => [c, 0])) as Record<ExpenseCategory, number>;
  for (const r of all) byCategory[r.category] += r.total;
  return {
    month,
    total: all.reduce((sum, r) => sum + r.total, 0),
    byCategory,
    items: query.category ? all.filter((r) => r.category === query.category) : all,
  };
}

export async function getReceipt(uid: string, id: string): Promise<Receipt> {
  const snap = await receiptsCol(uid).doc(id).get();
  if (!snap.exists) throw new NotFoundError('receipt_not_found', 'Receipt not found');
  return toReceipt(snap.id, snap.data() ?? {});
}
