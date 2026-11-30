/**
 * "Yêu cầu hoàn/hủy": the user asks to refund/cancel a recent outgoing payment. Simulated: only the status
 * changes to `refundRequested` (with time and optional reason) and a notification is written; no money
 * moves, and the recipient side of a transfer is not touched. Still counted in the monthly spending.
 */
import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, ConflictError, NotFoundError } from '../errors';
import {
  notificationsCol,
  toTransaction,
  transactionsCol,
  userDoc,
  type TransactionDto,
  type TxType,
} from './ledger';
import { formatVnd } from './money';

/** Outgoing payments to someone else can be disputed; own moves (top-up, withdraw, jar transfer) cannot. */
export const REFUNDABLE_TYPES: readonly TxType[] = ['expense', 'p2pOut', 'bankTransfer', 'phoneTopup'];
export const REFUND_WINDOW_DAYS = 30;
const DAY_MS = 24 * 60 * 60 * 1000;

export const refundRequestSchema = z.strictObject({
  reason: z
    .string()
    .trim()
    .max(200)
    .transform((v) => (v.length > 0 ? v : undefined))
    .optional(),
});
export type RefundRequestInput = z.infer<typeof refundRequestSchema>;

export async function requestRefund(
  uid: string,
  txId: string,
  input: RefundRequestInput,
  now: Date,
): Promise<TransactionDto> {
  const txRef = transactionsCol(uid).doc(txId);
  return db.runTransaction(async (tx) => {
    const [userSnap, txSnap] = await tx.getAll(userDoc(uid), txRef);
    if (!userSnap?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    if (!txSnap?.exists) throw new NotFoundError('transaction_not_found', 'Transaction not found');

    const current = toTransaction(txSnap.id, txSnap.data() ?? {});
    if (current.status === 'refundRequested') {
      throw new ConflictError('refund_already_requested', 'A refund was already requested for this transaction');
    }
    if (current.status !== 'success' || !REFUNDABLE_TYPES.includes(current.type)) {
      throw new BadRequestError('not_refundable', 'This transaction cannot be refunded');
    }
    const createdAt = current.createdAt ? Date.parse(current.createdAt) : Number.NaN;
    if (!(now.getTime() - createdAt <= REFUND_WINDOW_DAYS * DAY_MS)) {
      throw new BadRequestError('refund_window_expired', `Refunds can be requested within ${REFUND_WINDOW_DAYS} days`);
    }

    const requestedAt = Timestamp.fromDate(now);
    tx.update(txRef, {
      status: 'refundRequested',
      refundRequestedAt: requestedAt,
      refundReason: input.reason ?? null,
    });
    tx.create(notificationsCol(uid).doc(), {
      title: 'Đã gửi yêu cầu hoàn/hủy',
      body: `Yêu cầu hoàn/hủy giao dịch ${current.code} (${formatVnd(current.amount)}) đã được ghi nhận.`,
      read: false,
      createdAt: requestedAt,
      txId,
    });
    return toTransaction(txSnap.id, {
      ...txSnap.data(),
      status: 'refundRequested',
      refundRequestedAt: requestedAt,
      refundReason: input.reason ?? null,
    });
  });
}
