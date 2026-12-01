/**
 * Monthly plan ("Kế hoạch tháng", 6-jar method): expected monthly income plus a whole-number percent per
 * jar (total = 100), repeating every month until edited. `users/{uid}/plan/current`:
 * `{ income, percents: { jarId: 0..100 }, createdAt, updatedAt }`.
 *
 * - A spending jar's limit for the month = its planned amount. The limit lives in `users/{uid}/budgets/{jarId}`
 *   (see `budget_service.ts`), which this service keeps in sync (save plan, jar deleted / turned into savings).
 * - A savings jar is not limited or warned; it is tracked as "saved this month" (money that came into it).
 * - `distribute` splits an amount by the percents from the wallet into the jars.
 */
import {
  FieldPath,
  FieldValue,
  Timestamp,
  type DocumentData,
  type DocumentSnapshot,
  type QueryDocumentSnapshot,
  type Transaction as FirestoreTx,
} from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, InsufficientBalanceError, NotFoundError } from '../errors';
import {
  budgetPercent,
  budgetStatus,
  counterOf,
  flagsFor,
  monthQuery,
  savedByJar,
  spentByJar,
  type BudgetStatus,
} from './budget_service';
import {
  budgetsCol,
  docIdSchema,
  jarsCol,
  notificationsCol,
  planDoc,
  userDoc,
  writeTransaction,
  type TransactionDto,
} from './ledger';
import { amountSchema, formatVnd } from './money';
import { currentMonth } from './transaction_query_service';
import { DEFAULT_JARS, DEFAULT_PLAN_PERCENTS } from './user_service';

// ------------------------------------------------------------------------------------------- math

interface JarLike {
  id: string;
  name: string;
  order: number;
}

/**
 * Planned amount per jar: `floor(income × percent / 100)`; when the percents total 100 the leftover dong
 * go to the jar with the largest percent (tie → the lower `order`) so the amounts add up to `income`.
 * Jars with 0% are absent from the result.
 */
export function expectedAmounts(
  income: number,
  jars: readonly JarLike[],
  percents: ReadonlyMap<string, number>,
): Map<string, number> {
  const out = new Map<string, number>();
  let total = 0;
  let sum = 0;
  let best: { id: string; percent: number; order: number } | undefined;
  for (const jar of jars) {
    const percent = percents.get(jar.id) ?? 0;
    if (percent <= 0) continue;
    const amount = Math.floor((income * percent) / 100);
    out.set(jar.id, amount);
    total += percent;
    sum += amount;
    if (!best || percent > best.percent || (percent === best.percent && jar.order < best.order)) {
      best = { id: jar.id, percent, order: jar.order };
    }
  }
  if (total === 100 && best) out.set(best.id, (out.get(best.id) ?? 0) + (income - sum));
  return out;
}

const normName = (s: string) => s.trim().toLocaleLowerCase('vi');

/**
 * Default percents (55/10/10/10/10/5) for the jars: matched by name with the 6 default jars; a default
 * jar that was renamed still gets the percent of its slot (`order` 0–5) when no jar carries that default
 * name any more; every other jar (created by the user) gets 0.
 */
export function defaultPercents(jars: readonly JarLike[]): Map<string, number> {
  const names = DEFAULT_JARS.map((j) => normName(j.name));
  const present = new Set(jars.map((j) => normName(j.name)));
  const out = new Map<string, number>();
  for (const jar of jars) {
    const byName = names.indexOf(normName(jar.name));
    let percent = 0;
    if (byName >= 0) percent = DEFAULT_PLAN_PERCENTS[byName] ?? 0;
    else if (jar.order >= 0 && jar.order < names.length && !present.has(names[jar.order] ?? '')) {
      percent = DEFAULT_PLAN_PERCENTS[jar.order] ?? 0;
    }
    out.set(jar.id, percent);
  }
  return out;
}

// ------------------------------------------------------------------------------------------- shapes

interface JarInfo extends JarLike {
  icon: string;
  color: string;
  isSavings: boolean;
  balance: number;
  ref: DocumentSnapshot['ref'];
}

const toJarInfo = (d: QueryDocumentSnapshot | DocumentSnapshot): JarInfo => ({
  id: d.id,
  ref: d.ref,
  name: String(d.get('name') ?? ''),
  icon: String(d.get('icon') ?? 'other'),
  color: String(d.get('color') ?? '#9E9E9E'),
  isSavings: Boolean(d.get('isSavings')),
  order: Number(d.get('order') ?? 0),
  balance: Number(d.get('balance') ?? 0),
});

const percentsOf = (data: DocumentData | undefined): Map<string, number> =>
  new Map(Object.entries((data?.percents as Record<string, number> | undefined) ?? {}).map(([k, v]) => [k, Number(v)]));

export interface PlanItemDto {
  jarId: string;
  jarName: string;
  icon: string;
  color: string;
  isSavings: boolean;
  percent: number;
  /** Planned amount; null while there is no income yet (no plan saved). */
  amount: number | null;
}

export interface PlanDto {
  /** false → the percents are the defaults and nothing has been saved. */
  exists: boolean;
  income: number | null;
  /** Sum of the percents of the jars that exist; < 100 when a jar was deleted. */
  percentTotal: number;
  items: PlanItemDto[];
}

function buildPlan(jars: JarInfo[], plan: DocumentData | undefined): PlanDto {
  const exists = plan !== undefined;
  const percents = exists ? percentsOf(plan) : defaultPercents(jars);
  const income = exists ? Number(plan.income ?? 0) : null;
  const amounts = income === null ? new Map<string, number>() : expectedAmounts(income, jars, percents);
  const items = jars.map((j) => ({
    jarId: j.id,
    jarName: j.name,
    icon: j.icon,
    color: j.color,
    isSavings: j.isSavings,
    percent: percents.get(j.id) ?? 0,
    amount: income === null ? null : (amounts.get(j.id) ?? 0),
  }));
  return { exists, income, percentTotal: items.reduce((s, i) => s + i.percent, 0), items };
}

const userNotFound = () => new NotFoundError('user_not_found', 'User profile not found');
const planNotFound = () => new NotFoundError('plan_not_found', 'No monthly plan yet');
const percentNot100 = () => new BadRequestError('plan_percent_not_100', 'The jar percents must add up to 100');

// ------------------------------------------------------------------------------------------- read / save

export const savePlanSchema = z.strictObject({
  income: amountSchema,
  /** Percent per jar id; jars left out are 0%. */
  percents: z.record(docIdSchema, z.number().int().min(0).max(100)),
});
export type SavePlanInput = z.infer<typeof savePlanSchema>;

/** The saved plan, or the defaults (`exists: false`) when none was saved yet. */
export async function getPlan(uid: string): Promise<PlanDto> {
  const [userSnap, jarsSnap, planSnap] = await Promise.all([
    userDoc(uid).get(),
    jarsCol(uid).orderBy('order').get(),
    planDoc(uid).get(),
  ]);
  if (!userSnap.exists) throw userNotFound();
  return buildPlan(jarsSnap.docs.map(toJarInfo), planSnap.exists ? planSnap.data() : undefined);
}

/**
 * Saves the plan (total must be 100) and re-derives the spending limits. Limits that change are replaced;
 * the alert flags are re-set to the present state so nothing is announced retroactively.
 */
export async function savePlan(uid: string, input: SavePlanInput, now: Date): Promise<PlanDto> {
  const planRef = planDoc(uid);
  const month = currentMonth(now);
  const ts = Timestamp.fromDate(now);
  return db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userDoc(uid));
    const jarsSnap = await tx.get(jarsCol(uid).orderBy('order'));
    const budgetsSnap = await tx.get(budgetsCol(uid));
    const planSnap = await tx.get(planRef);
    if (!userSnap.exists) throw userNotFound();

    const jars = jarsSnap.docs.map(toJarInfo);
    const known = new Set(jars.map((j) => j.id));
    if (Object.keys(input.percents).some((id) => !known.has(id))) {
      throw new NotFoundError('jar_not_found', 'Jar not found');
    }
    const total = Object.values(input.percents).reduce((s, p) => s + p, 0);
    if (total !== 100) throw percentNot100();

    const amounts = expectedAmounts(input.income, jars, new Map(Object.entries(input.percents)));
    const existing = new Map(budgetsSnap.docs.map((d) => [d.id, d]));
    for (const jar of jars) {
      const amount = amounts.get(jar.id) ?? 0;
      const limit = !jar.isSavings && amount > 0 ? amount : null;
      const doc = existing.get(jar.id);
      if (limit === null) {
        if (doc) tx.delete(doc.ref);
      } else if (!doc) {
        tx.set(budgetsCol(uid).doc(jar.id), { limit, createdAt: ts, updatedAt: ts });
      } else if (Number(doc.get('limit')) !== limit) {
        const counter = counterOf(doc.data(), month);
        tx.set(
          doc.ref,
          {
            limit,
            updatedAt: ts,
            ...(counter ? { months: { [month]: { spent: counter.spent, ...flagsFor(counter.spent, limit) } } } : {}),
          },
          { merge: true },
        );
      }
    }
    for (const [id, doc] of existing) if (!known.has(id)) tx.delete(doc.ref); // limit of a vanished jar

    const data = {
      income: input.income,
      percents: input.percents,
      createdAt: planSnap.exists ? (planSnap.get('createdAt') ?? ts) : ts,
      updatedAt: ts,
    };
    tx.set(planRef, data);
    return buildPlan(jars, data);
  });
}

// ------------------------------------------------------------------------------------------- progress

export interface PlanProgressItem {
  jarId: string;
  jarName: string;
  icon: string;
  color: string;
  kind: 'spending' | 'savings';
  percent: number;
  planned: number;
  /** Spending jars: spent this month. */
  used: number | null;
  /** Spending jars: planned − used (negative = over the plan). */
  remaining: number | null;
  /** used × 100 / planned, 1 decimal (null when planned is 0). */
  usedPercent: number | null;
  /** Savings jars: money that came in this month. */
  saved: number | null;
  savedPercent: number | null;
  /** ok < 80%, warning ≥ 80%, exceeded ≥ 100% for spending jars; `none` for savings jars. */
  status: BudgetStatus;
}

export interface PlanProgress {
  month: string;
  hasPlan: boolean;
  income: number | null;
  percentTotal: number;
  totals: {
    spendingPlanned: number;
    spendingUsed: number;
    spendingRemaining: number;
    savingsPlanned: number;
    savingsSaved: number;
  };
  /** Jars with a percent > 0, in jar order. */
  items: PlanProgressItem[];
}

const EMPTY_TOTALS = {
  spendingPlanned: 0,
  spendingUsed: 0,
  spendingRemaining: 0,
  savingsPlanned: 0,
  savingsSaved: 0,
};

/** Plan vs. reality for a month (default: the current month), using the plan as it is now. */
export async function planProgress(uid: string, month: string | undefined, now: Date): Promise<PlanProgress> {
  const m = month ?? currentMonth(now);
  const [userSnap, jarsSnap, planSnap, budgetsSnap] = await Promise.all([
    userDoc(uid).get(),
    jarsCol(uid).orderBy('order').get(),
    planDoc(uid).get(),
    budgetsCol(uid).get(),
  ]);
  if (!userSnap.exists) throw userNotFound();
  if (!planSnap.exists) {
    return { month: m, hasPlan: false, income: null, percentTotal: 0, totals: { ...EMPTY_TOTALS }, items: [] };
  }

  const jars = jarsSnap.docs.map(toJarInfo);
  const plan = buildPlan(jars, planSnap.data());
  const budgets = new Map(budgetsSnap.docs.map((d) => [d.id, d.data()]));
  const tracked = plan.items.filter((i) => i.percent > 0);
  const counters = new Map(tracked.map((i) => [i.jarId, counterOf(budgets.get(i.jarId), m)]));
  const needScan = tracked.some((i) => i.isSavings || counters.get(i.jarId) === undefined);
  const docs = needScan ? (await monthQuery(uid, m).get()).docs : [];
  const spent = spentByJar(docs);
  const saved = savedByJar(docs);

  const totals = { ...EMPTY_TOTALS };
  const items: PlanProgressItem[] = tracked.map((i) => {
    const planned = i.amount ?? 0;
    const base = { jarId: i.jarId, jarName: i.jarName, icon: i.icon, color: i.color, percent: i.percent, planned };
    if (i.isSavings) {
      const got = saved.get(i.jarId) ?? 0;
      totals.savingsPlanned += planned;
      totals.savingsSaved += got;
      return {
        ...base,
        kind: 'savings',
        used: null,
        remaining: null,
        usedPercent: null,
        saved: got,
        savedPercent: planned > 0 ? budgetPercent(got, planned) : null,
        status: 'none',
      };
    }
    const used = counters.get(i.jarId)?.spent ?? spent.get(i.jarId) ?? 0;
    totals.spendingPlanned += planned;
    totals.spendingUsed += used;
    return {
      ...base,
      kind: 'spending',
      used,
      remaining: planned - used,
      usedPercent: planned > 0 ? budgetPercent(used, planned) : null,
      saved: null,
      savedPercent: null,
      status: planned > 0 ? budgetStatus(used, planned) : 'none',
    };
  });
  totals.spendingRemaining = totals.spendingPlanned - totals.spendingUsed;
  return { month: m, hasPlan: true, income: plan.income, percentTotal: plan.percentTotal, totals, items };
}

// ------------------------------------------------------------------------------------------- distribute

export const distributeSchema = z.strictObject({ amount: amountSchema });
export type DistributeInput = z.infer<typeof distributeSchema>;

export interface Distribution {
  amount: number;
  transactions: TransactionDto[];
  items: { jarId: string; jarName: string; amount: number }[];
}

export const DISTRIBUTE_NOTE = 'Chia thu nhập theo kế hoạch';

/**
 * Splits `amount` from the wallet into the planned jars (same rounding as the plan) in ONE Firestore
 * transaction: one `jarTransfer` per jar (internal, so it is not "spending") and one notification.
 * Not enough money in the wallet → 400 and nothing is written.
 */
export async function distribute(uid: string, input: DistributeInput, now: Date): Promise<Distribution> {
  const userRef = userDoc(uid);
  return db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    const jarsSnap = await tx.get(jarsCol(uid).orderBy('order'));
    const planSnap = await tx.get(planDoc(uid));
    if (!userSnap.exists) throw userNotFound();
    if (!planSnap.exists) throw planNotFound();

    const jars = jarsSnap.docs.map(toJarInfo);
    const percents = percentsOf(planSnap.data());
    const total = jars.reduce((s, j) => s + (percents.get(j.id) ?? 0), 0);
    if (total !== 100) throw percentNot100();

    const wallet = Number(userSnap.get('walletBalance') ?? 0);
    if (wallet < input.amount) throw new InsufficientBalanceError();

    const shares = expectedAmounts(input.amount, jars, percents);
    const receivers = jars.filter((j) => (shares.get(j.id) ?? 0) > 0);
    tx.update(userRef, { walletBalance: wallet - input.amount });

    const transactions: TransactionDto[] = [];
    const items: Distribution['items'] = [];
    for (const jar of receivers) {
      const share = shares.get(jar.id) ?? 0;
      tx.update(jar.ref, { balance: jar.balance + share });
      transactions.push(
        writeTransaction(tx, uid, now, {
          type: 'jarTransfer',
          title: `Chuyển từ Ví sang hũ ${jar.name}`,
          amount: share,
          direction: 'internal',
          status: 'success',
          source: { kind: 'wallet', id: null, label: 'Ví' },
          target: { kind: 'jar', id: jar.id, label: jar.name },
          note: DISTRIBUTE_NOTE,
        }),
      );
      items.push({ jarId: jar.id, jarName: jar.name, amount: share });
    }
    tx.create(notificationsCol(uid).doc(), {
      title: 'Đã chia thu nhập vào hũ',
      body: `Đã chia ${formatVnd(input.amount)} từ Ví vào ${receivers.length} hũ theo kế hoạch tháng.`,
      read: false,
      createdAt: Timestamp.fromDate(now),
      txId: null,
    });
    return { amount: input.amount, transactions, items };
  });
}

// ------------------------------------------------------------------------------------------- jar changes

/**
 * For `updateJar` when `isSavings` changes (call before the first write, inside the jar transaction).
 * Returns the writes to run afterwards: a jar turned into savings loses its limit; a jar turned into a
 * spending jar gets the limit of its planned amount.
 */
export async function prepareSavingsToggle(
  tx: FirestoreTx,
  uid: string,
  jarId: string,
  nowSavings: boolean,
): Promise<() => void> {
  const budgetRef = budgetsCol(uid).doc(jarId);
  const [planSnap, budgetSnap] = await tx.getAll(planDoc(uid), budgetRef);
  if (nowSavings) {
    return () => {
      if (budgetSnap?.exists) tx.delete(budgetRef);
    };
  }
  const percents = percentsOf(planSnap?.data());
  if (!planSnap?.exists || (percents.get(jarId) ?? 0) <= 0) return () => undefined;

  const jars = (await tx.get(jarsCol(uid))).docs.map(toJarInfo);
  const amount = expectedAmounts(Number(planSnap.get('income') ?? 0), jars, percents).get(jarId) ?? 0;
  const ts = Timestamp.now();
  return () => {
    if (amount <= 0) return;
    tx.set(
      budgetRef,
      { limit: amount, updatedAt: ts, ...(budgetSnap?.exists ? {} : { createdAt: ts }) },
      { merge: true },
    );
  };
}

/** For `deleteJar`: drops the jar's percent from the plan (inside the same transaction, after its reads). */
export function removeJarFromPlan(tx: FirestoreTx, uid: string, plan: DocumentSnapshot | undefined, jarId: string): void {
  if (!plan?.exists) return;
  if (percentsOf(plan.data()).has(jarId)) {
    tx.update(planDoc(uid), new FieldPath('percents', jarId), FieldValue.delete());
  }
}
