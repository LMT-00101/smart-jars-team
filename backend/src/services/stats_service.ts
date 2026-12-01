import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import { NotFoundError } from '../errors';
import { jarsCol, toTransaction, transactionsCol, userDoc, type TransactionDto } from './ledger';
import { currentMonth, isCountedSpending, monthBounds } from './transaction_query_service';

export const MAX_STATS_MONTHS = 12;
export const DEFAULT_STATS_MONTHS = 6;

export const monthlyQuerySchema = z.strictObject({
  months: z.coerce.number().int().min(1).max(MAX_STATS_MONTHS).default(DEFAULT_STATS_MONTHS),
});
export type MonthlyQuery = z.infer<typeof monthlyQuerySchema>;

export interface MonthlyStat {
  month: string;
  income: number;
  expense: number;
}

export interface MonthlyStats {
  /** Oldest first, the last one is the current month. Months without activity are 0 / 0. */
  months: MonthlyStat[];
}

/** Income = successful top-ups and money received from other users. */
const isIncome = (t: TransactionDto) => t.status === 'success' && (t.type === 'topup' || t.type === 'p2pIn');

/** The `count` months ending at `end` (YYYY-MM), oldest first. */
function monthsEndingAt(end: string, count: number): string[] {
  let year = Number(end.slice(0, 4));
  let month = Number(end.slice(5, 7));
  const out: string[] = [];
  for (let i = 0; i < count; i++) {
    out.unshift(`${year}-${String(month).padStart(2, '0')}`);
    if (month === 1) {
      year -= 1;
      month = 12;
    } else {
      month -= 1;
    }
  }
  return out;
}

async function requireUser(uid: string): Promise<void> {
  if (!(await userDoc(uid).get()).exists) throw new NotFoundError('user_not_found', 'User profile not found');
}

/** Income and spending ("Tổng chi" rule) of each of the last N months, from one range query. */
export async function monthlyStats(uid: string, input: MonthlyQuery, now: Date): Promise<MonthlyStats> {
  await requireUser(uid);
  const months = monthsEndingAt(currentMonth(now), input.months);
  const stats = new Map<string, MonthlyStat>(months.map((m) => [m, { month: m, income: 0, expense: 0 }]));
  const first = months[0]!;
  const last = months[months.length - 1]!;
  const snap = await transactionsCol(uid)
    .where('createdAt', '>=', Timestamp.fromDate(monthBounds(first).start))
    .where('createdAt', '<', Timestamp.fromDate(monthBounds(last).end))
    .get();
  for (const doc of snap.docs) {
    const t = toTransaction(doc.id, doc.data());
    if (!t.createdAt) continue;
    const stat = stats.get(currentMonth(new Date(t.createdAt)));
    if (!stat) continue;
    if (isIncome(t)) stat.income += t.amount;
    if (isCountedSpending(t)) stat.expense += t.amount;
  }
  return { months: months.map((m) => stats.get(m)!) };
}

export type SpendKind = 'jar' | 'wallet' | 'card';

export interface JarSpend {
  kind: SpendKind;
  /** Jar id; null for the wallet and linked cards. */
  id: string | null;
  label: string;
  /** Jar colour (#RRGGBB); null for the wallet and cards. */
  color: string | null;
  icon: string | null;
  amount: number;
  /** Share of `total`, 1 decimal. */
  percent: number;
}

export interface SpendByJar {
  month: string;
  /** Equals "Tổng chi" of the month. */
  total: number;
  /** Biggest first; only sources with spending. */
  items: JarSpend[];
}

/** Spending of a month grouped by where the money came from (jar, wallet, or a linked card/bank). */
export async function spendByJar(uid: string, month: string | undefined, now: Date): Promise<SpendByJar> {
  await requireUser(uid);
  const m = month ?? currentMonth(now);
  const { start, end } = monthBounds(m);
  const [txSnap, jarSnap] = await Promise.all([
    transactionsCol(uid)
      .where('createdAt', '>=', Timestamp.fromDate(start))
      .where('createdAt', '<', Timestamp.fromDate(end))
      .get(),
    jarsCol(uid).get(),
  ]);
  const jars = new Map(
    jarSnap.docs.map((d) => [
      d.id,
      { name: String(d.get('name') ?? ''), color: String(d.get('color') ?? '#9E9E9E'), icon: String(d.get('icon') ?? 'other') },
    ]),
  );

  const groups = new Map<string, Omit<JarSpend, 'percent'>>();
  let total = 0;
  for (const doc of txSnap.docs) {
    const t = toTransaction(doc.id, doc.data());
    if (!isCountedSpending(t)) continue;
    total += t.amount;
    const src = t.source;
    let key: string;
    let base: Omit<JarSpend, 'amount' | 'percent'>;
    if (src?.kind === 'jar' && src.id) {
      // Current name/colour when the jar still exists, the label saved on the transaction otherwise.
      const jar = jars.get(src.id);
      key = `jar:${src.id}`;
      base = { kind: 'jar', id: src.id, label: jar?.name ?? src.label, color: jar?.color ?? null, icon: jar?.icon ?? null };
    } else if (src?.kind === 'wallet') {
      key = 'wallet';
      base = { kind: 'wallet', id: null, label: src.label, color: null, icon: null };
    } else {
      key = 'card';
      base = { kind: 'card', id: null, label: 'card', color: null, icon: null };
    }
    const group = groups.get(key);
    if (group) group.amount += t.amount;
    else groups.set(key, { ...base, amount: t.amount });
  }

  const items = [...groups.values()]
    .sort((a, b) => b.amount - a.amount || a.label.localeCompare(b.label))
    .map((g) => ({ ...g, percent: total === 0 ? 0 : Math.round((g.amount / total) * 1000) / 10 }));
  return { month: m, total, items };
}
