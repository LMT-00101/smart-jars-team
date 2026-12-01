/**
 * Spending limits behind the monthly plan ("Kế hoạch tháng", see `plan_service.ts`).
 *
 * `users/{uid}/budgets/{jarId}` is derived from the plan: it exists for a spending jar (not savings) whose
 * planned amount is > 0, `limit` = that amount. It also holds a counter per month:
 * `months: { "YYYY-MM": { spent, warned80, warned100 } }`. "Spent" follows the "Tổng chi" rule (see
 * `isCountedSpending`) restricted to transactions whose source is the jar. Every money flow that spends
 * from a jar calls `readBudgetForSpend` (before its first write) and `applyBudgetSpend` (after writing the
 * transaction), so the counter and the 80% / 100% notifications are updated in the same Firestore
 * transaction. A month without a counter is computed once from that month's transactions (so data from
 * before the budget existed is still right).
 */
import {
  Timestamp,
  type DocumentData,
  type DocumentReference,
  type QueryDocumentSnapshot,
  type Transaction as FirestoreTx,
} from 'firebase-admin/firestore';
import { budgetsCol, notificationsCol, transactionsCol } from './ledger';
import { formatVnd } from './money';
import { currentMonth, isCountedSpending, monthBounds } from './transaction_query_service';

export type BudgetStatus = 'none' | 'ok' | 'warning' | 'exceeded';

export interface MonthCounter {
  spent: number;
  warned80: boolean;
  warned100: boolean;
}

/** exceeded ≥ 100%, warning ≥ 80%, else ok. Integer comparison (no rounding): 79.96% is still ok. */
export function budgetStatus(spent: number, limit: number): Exclude<BudgetStatus, 'none'> {
  if (spent >= limit) return 'exceeded';
  if (spent * 100 >= limit * 80) return 'warning';
  return 'ok';
}

/** Percentage of the limit used, rounded to one decimal. */
export const budgetPercent = (spent: number, limit: number) => Math.round((spent * 1000) / limit) / 10;

/** Which alerts are already "used up" at this spending level (set silently when the limit changes). */
export const flagsFor = (spent: number, limit: number) => ({
  warned80: spent * 100 >= limit * 80,
  warned100: spent >= limit,
});

export function monthQuery(uid: string, month: string) {
  const { start, end } = monthBounds(month);
  return transactionsCol(uid)
    .where('createdAt', '>=', Timestamp.fromDate(start))
    .where('createdAt', '<', Timestamp.fromDate(end));
}

/** Counted spending of a month per jar id (filtering is in memory, like the monthly total). */
export function spentByJar(docs: QueryDocumentSnapshot[]): Map<string, number> {
  const totals = new Map<string, number>();
  for (const d of docs) {
    const data = d.data();
    const source = data.source as { kind?: string; id?: string | null } | undefined;
    if (source?.kind !== 'jar' || !source.id) continue;
    if (!isCountedSpending({ status: data.status, type: data.type })) continue;
    totals.set(source.id, (totals.get(source.id) ?? 0) + Number(data.amount ?? 0));
  }
  return totals;
}

/**
 * Net money saved in each jar in a month ("đã để dành"): money that came INTO the jar (successful
 * jarTransfer / topup whose target is the jar, which includes the plan distribution) minus money that
 * went OUT of it (any successful transaction whose source is the jar: jarTransfer out — also sweeping to
 * the wallet —, withdraw, p2pOut, bankTransfer, expense, phoneTopup). Never below 0.
 */
export function savedByJar(docs: QueryDocumentSnapshot[]): Map<string, number> {
  const totals = new Map<string, number>();
  const add = (jarId: string, delta: number) => totals.set(jarId, (totals.get(jarId) ?? 0) + delta);
  for (const d of docs) {
    const data = d.data();
    if (data.status !== 'success') continue;
    const amount = Number(data.amount ?? 0);
    const target = data.target as { kind?: string; id?: string | null } | undefined;
    if (target?.kind === 'jar' && target.id && (data.type === 'jarTransfer' || data.type === 'topup')) {
      add(target.id, amount);
    }
    const source = data.source as { kind?: string; id?: string | null } | undefined;
    if (source?.kind === 'jar' && source.id && OUTFLOW_TYPES.includes(data.type)) add(source.id, -amount);
  }
  for (const [id, v] of totals) totals.set(id, Math.max(0, v));
  return totals;
}

const OUTFLOW_TYPES: readonly string[] = ['jarTransfer', 'withdraw', 'p2pOut', 'bankTransfer', 'expense', 'phoneTopup'];

export const counterOf = (budget: DocumentData | undefined, month: string): MonthCounter | undefined => {
  const c = (budget?.months as Record<string, DocumentData> | undefined)?.[month];
  if (!c) return undefined;
  return { spent: Number(c.spent ?? 0), warned80: Boolean(c.warned80), warned100: Boolean(c.warned100) };
};

/** State read before a spend from a jar, passed back to `applyBudgetSpend`. */
export interface BudgetSpendState {
  ref: DocumentReference;
  jarName: string;
  limit: number;
  /** Month (VN) the transaction belongs to. */
  month: string;
  counter: MonthCounter;
}

/**
 * Inside a Firestore transaction, BEFORE the first write: reads the jar's limit and the counter of the
 * month of `at`. `null` when the jar has no limit. A month without a counter is computed from its
 * transactions (once; the result is stored by `applyBudgetSpend`).
 */
export async function readBudgetForSpend(
  tx: FirestoreTx,
  uid: string,
  jarId: string,
  jarName: string,
  at: Date,
): Promise<BudgetSpendState | null> {
  const ref = budgetsCol(uid).doc(jarId);
  const snap = await tx.get(ref);
  if (!snap.exists) return null;
  const limit = Number(snap.get('limit') ?? 0);
  const month = currentMonth(at);
  let counter = counterOf(snap.data(), month);
  if (!counter) {
    const spent = spentByJar((await tx.get(monthQuery(uid, month))).docs).get(jarId) ?? 0;
    counter = { spent, ...flagsFor(spent, limit) };
  }
  return { ref, jarName, limit, month, counter };
}

const percentText = (p: number) => p.toFixed(1).replace('.', ',');

/**
 * Inside the same transaction, after writing the spending transaction `txId`: adds `amount` to the
 * counter and, when the jar crosses 80% or 100% of its limit for the first time this month, writes ONE
 * notification (a jump over both thresholds only sends "exceeded"). Month of the transaction ≠ current
 * month (a back-dated receipt) updates the counter but sends nothing.
 */
export function applyBudgetSpend(
  tx: FirestoreTx,
  uid: string,
  state: BudgetSpendState | null,
  amount: number,
  now: Date,
  txId: string,
): void {
  if (!state) return;
  const { limit, month } = state;
  const spent = state.counter.spent + amount;
  let { warned80, warned100 } = state.counter;
  let alert: 'budgetWarning' | 'budgetExceeded' | null = null;
  if (month === currentMonth(now)) {
    if (!warned100 && spent >= limit) {
      alert = 'budgetExceeded';
      warned80 = true;
      warned100 = true;
    } else if (!warned80 && spent * 100 >= limit * 80) {
      alert = 'budgetWarning';
      warned80 = true;
    }
  }
  tx.set(state.ref, { months: { [month]: { spent, warned80, warned100 } } }, { merge: true });
  if (!alert) return;

  const [year, mm] = month.split('-');
  const detail = `${percentText(budgetPercent(spent, limit))}% kế hoạch chi tháng ${mm}/${year} (${formatVnd(spent)} / ${formatVnd(limit)})`;
  tx.create(notificationsCol(uid).doc(), {
    title: alert === 'budgetExceeded' ? `Hũ ${state.jarName} đã vượt kế hoạch` : `Hũ ${state.jarName} sắp hết kế hoạch chi`,
    body:
      alert === 'budgetExceeded'
        ? `Hũ ${state.jarName} đã dùng ${detail}.`
        : `Hũ ${state.jarName} đã dùng ${detail}. Hãy cân nhắc chi tiêu.`,
    read: false,
    createdAt: Timestamp.fromDate(now),
    txId,
    type: alert,
  });
}
