import { z } from 'zod';
import { db } from '../config/firebase';
import { InsufficientBalanceError, NotFoundError, ValidationError } from '../errors';
import { applyBudgetSpend, readBudgetForSpend } from './budget_service';
import {
  docIdSchema,
  jarsCol,
  noteSchema,
  userDoc,
  writeTransactionAndNotification,
  type TransactionDto,
} from './ledger';
import { amountSchema, formatVnd } from './money';

/** Expense categories (English codes; the app translates). Values are the Vietnamese labels used in titles. */
export const EXPENSE_CATEGORY_LABELS = {
  food: 'Ăn uống',
  transport: 'Di chuyển',
  shopping: 'Mua sắm',
  bills: 'Hóa đơn',
  entertainment: 'Giải trí',
  health: 'Sức khỏe',
  education: 'Giáo dục',
  other: 'Khác',
} as const;
export type ExpenseCategory = keyof typeof EXPENSE_CATEGORY_LABELS;
export const EXPENSE_CATEGORIES = Object.keys(EXPENSE_CATEGORY_LABELS) as [
  ExpenseCategory,
  ...ExpenseCategory[],
];

/** Tolerance for clock differences between phone and server when checking `spentAt`. */
const FUTURE_TOLERANCE_MS = 5 * 60 * 1000;

export const expenseSchema = z.strictObject({
  jarId: docIdSchema,
  amount: amountSchema,
  category: z.enum(EXPENSE_CATEGORIES),
  note: noteSchema,
  /** When the money was spent (ISO 8601 with offset); defaults to now. */
  spentAt: z.iso.datetime({ offset: true }).optional(),
});
export type ExpenseInput = z.infer<typeof expenseSchema>;

/**
 * Records spending from a jar in one Firestore transaction: decreases the jar balance and writes an
 * `expense` transaction (dated `spentAt`) and a notification.
 */
export async function recordExpense(uid: string, input: ExpenseInput, now: Date): Promise<TransactionDto> {
  const spentAt = input.spentAt ? new Date(input.spentAt) : now;
  if (spentAt.getTime() > now.getTime() + FUTURE_TOLERANCE_MS) {
    throw new ValidationError('spentAt: must not be in the future');
  }
  const userRef = userDoc(uid);
  const jarRef = jarsCol(uid).doc(input.jarId);
  const categoryLabel = EXPENSE_CATEGORY_LABELS[input.category];

  return db.runTransaction(async (tx) => {
    const [userSnap, jarSnap] = await tx.getAll(userRef, jarRef);
    if (!userSnap?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    if (!jarSnap?.exists) throw new NotFoundError('jar_not_found', 'Jar not found');

    const balance = Number(jarSnap.get('balance') ?? 0);
    if (balance < input.amount) throw new InsufficientBalanceError();
    const jarName = String(jarSnap.get('name') ?? '');
    const budget = await readBudgetForSpend(tx, uid, input.jarId, jarName, spentAt);
    tx.update(jarRef, { balance: balance - input.amount });

    const transaction = writeTransactionAndNotification(
      tx,
      uid,
      now,
      {
        type: 'expense',
        title: `Chi tiêu ${categoryLabel}`,
        amount: input.amount,
        direction: 'out',
        status: 'success',
        source: { kind: 'jar', id: input.jarId, label: jarName },
        target: { kind: 'merchant', id: null, label: categoryLabel },
        category: input.category,
        note: input.note,
        createdAt: spentAt,
      },
      {
        title: 'Đã ghi nhận chi tiêu',
        body: `Đã chi ${formatVnd(input.amount)} từ hũ ${jarName} (${categoryLabel}).`,
      },
    );
    applyBudgetSpend(tx, uid, budget, input.amount, now, transaction.id);
    return transaction;
  });
}
