import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import { NotFoundError } from '../errors';
import { toTransaction, transactionsCol, userDoc, type TransactionDto, type TxStatus, type TxType } from './ledger';
import { amountDigits, normalizeSearch } from './search_text';

/** Vietnam is UTC+7 all year (no daylight saving). Months are cut at Vietnamese midnight. */
const VN_OFFSET_MS = 7 * 60 * 60 * 1000;

/** Transaction types counted as spending in the monthly total ("Tổng chi"). Withdrawals to the user's
 * own card and jar transfers are not spending. Only `status: success` counts. */
export const SPENDING_TYPES: readonly TxType[] = ['expense', 'p2pOut', 'bankTransfer', 'phoneTopup'];

/** A refund request does not give the money back (simulated), so it still counts as spent. */
export const COUNTED_STATUSES: readonly TxStatus[] = ['success', 'refundRequested'];

export const monthSchema = z
  .string()
  .regex(/^\d{4}-(0[1-9]|1[0-2])$/, 'month must be YYYY-MM')
  .optional();

export interface TransactionHistory {
  month: string;
  totalSpent: number;
  previousMonth: string;
  previousTotalSpent: number;
  /** (totalSpent − previousTotalSpent) / previousTotalSpent × 100, 1 decimal; null when the previous month is 0. */
  changePercent: number | null;
  /** Newest first. */
  items: TransactionDto[];
}

interface Month {
  year: number;
  /** 1–12 */
  month: number;
}

const format = (m: Month) => `${m.year}-${String(m.month).padStart(2, '0')}`;
const parseMonth = (s: string): Month => ({ year: Number(s.slice(0, 4)), month: Number(s.slice(5, 7)) });
const previous = (m: Month): Month => (m.month === 1 ? { year: m.year - 1, month: 12 } : { ...m, month: m.month - 1 });
/** First instant of the month in Vietnam. */
const startOf = (m: Month) => new Date(Date.UTC(m.year, m.month - 1, 1) - VN_OFFSET_MS);
const next = (m: Month): Month => (m.month === 12 ? { year: m.year + 1, month: 1 } : { ...m, month: m.month + 1 });

/** Month (in Vietnam) that contains `now`. */
export function currentMonth(now: Date): string {
  const vn = new Date(now.getTime() + VN_OFFSET_MS);
  return format({ year: vn.getUTCFullYear(), month: vn.getUTCMonth() + 1 });
}

async function transactionsIn(uid: string, m: Month): Promise<TransactionDto[]> {
  const snap = await transactionsCol(uid)
    .where('createdAt', '>=', Timestamp.fromDate(startOf(m)))
    .where('createdAt', '<', Timestamp.fromDate(startOf(next(m))))
    .orderBy('createdAt', 'desc')
    .get();
  return snap.docs.map((d) => toTransaction(d.id, d.data()));
}

/** Whether a transaction counts as spending ("Tổng chi"): successful (or refund-requested) spending types. */
export const isCountedSpending = (t: { status: TxStatus; type: TxType }) =>
  COUNTED_STATUSES.includes(t.status) && SPENDING_TYPES.includes(t.type);

export const totalSpent = (items: TransactionDto[]) =>
  items.filter(isCountedSpending).reduce((sum, t) => sum + t.amount, 0);

/** `[start, end)` of a `YYYY-MM` month in Vietnam time. */
export function monthBounds(month: string): { start: Date; end: Date } {
  const m = parseMonth(month);
  return { start: startOf(m), end: startOf(next(m)) };
}

/** Transactions of one month (default: the current month) with spending totals vs the previous month. */
export async function listTransactions(uid: string, month: string | undefined, now: Date): Promise<TransactionHistory> {
  const m = parseMonth(month ?? currentMonth(now));
  const prev = previous(m);
  const [userSnap, items, prevItems] = await Promise.all([
    userDoc(uid).get(),
    transactionsIn(uid, m),
    transactionsIn(uid, prev),
  ]);
  if (!userSnap.exists) throw new NotFoundError('user_not_found', 'User profile not found');

  const total = totalSpent(items);
  const prevTotal = totalSpent(prevItems);
  return {
    month: format(m),
    totalSpent: total,
    previousMonth: format(prev),
    previousTotalSpent: prevTotal,
    changePercent: prevTotal === 0 ? null : Math.round(((total - prevTotal) / prevTotal) * 1000) / 10,
    items,
  };
}

export async function getTransaction(uid: string, id: string): Promise<TransactionDto> {
  const snap = await transactionsCol(uid).doc(id).get();
  if (!snap.exists) throw new NotFoundError('transaction_not_found', 'Transaction not found');
  return toTransaction(snap.id, snap.data() ?? {});
}

export const DEFAULT_SEARCH_LIMIT = 50;
export const MAX_SEARCH_LIMIT = 200;
/** Firestore has no full-text search: at most this many of the newest transactions are scanned. */
export const MAX_SEARCH_SCAN = 5000;
const SEARCH_PAGE = 500;

export const searchQuerySchema = z.strictObject({
  q: z.string().trim().min(1, 'q is required').max(100),
  limit: z.coerce.number().int().min(1).max(MAX_SEARCH_LIMIT).default(DEFAULT_SEARCH_LIMIT),
});
export type SearchQuery = z.infer<typeof searchQuerySchema>;

export interface TransactionSearchResult {
  query: string;
  /** Newest first. */
  items: TransactionDto[];
}

/** Whether `t` matches the normalized text `q` (or the amount digits `digits`). */
function matches(t: TransactionDto, q: string, digits: string | null): boolean {
  if (digits !== null && String(t.amount).includes(digits)) return true;
  const haystack = [t.title, t.note ?? '', t.code, t.source?.label ?? '', t.target?.label ?? '']
    .map(normalizeSearch)
    .join('\n');
  return haystack.includes(q);
}

/**
 * Searches the user's whole history (newest first): title, note, code, source/target labels, ignoring case
 * and Vietnamese diacritics; a numeric query also matches amounts containing those digits.
 */
export async function searchTransactions(uid: string, input: SearchQuery): Promise<TransactionSearchResult> {
  if (!(await userDoc(uid).get()).exists) throw new NotFoundError('user_not_found', 'User profile not found');
  const q = normalizeSearch(input.q);
  const digits = amountDigits(input.q);
  const items: TransactionDto[] = [];
  let query = transactionsCol(uid).orderBy('createdAt', 'desc').limit(SEARCH_PAGE);
  for (let scanned = 0; scanned < MAX_SEARCH_SCAN && items.length < input.limit; ) {
    const page = await query.get();
    for (const doc of page.docs) {
      const t = toTransaction(doc.id, doc.data());
      if (matches(t, q, digits)) items.push(t);
      if (items.length >= input.limit) break;
    }
    scanned += page.size;
    const last = page.docs.at(-1);
    if (page.size < SEARCH_PAGE || !last) break;
    query = query.startAfter(last);
  }
  return { query: input.q, items };
}
