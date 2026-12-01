/**
 * Phone top-ups ("Nạp tiền điện thoại") from the wallet or any jar, through the `PhoneTopupGateway`.
 * Like bank transfers, the carrier is asked before the Firestore transaction; a refusal is recorded as a
 * `failed` transaction (no money moves), a success debits the source and writes a `phoneTopup`
 * transaction with an `order`, both with a notification.
 */
import { randomInt } from 'node:crypto';
import type { DocumentReference, DocumentSnapshot } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, InsufficientBalanceError, NotFoundError } from '../errors';
import { applyBudgetSpend, readBudgetForSpend } from './budget_service';
import { carrierOf, TOPUP_AMOUNTS, type Carrier } from './carriers';
import { userDoc, writeTransactionAndNotification, type TransactionDto } from './ledger';
import { formatVnd } from './money';
import type { PhoneTopupGateway, PhoneTopupRejectReason } from './phone_topup_gateway';
import { phoneSchema } from './schemas';
import { endpointRef, endpointSchema, sideFromSnapshot, type Side } from './wallet_or_jar';

export const phoneTopupSchema = z.strictObject({
  phone: phoneSchema,
  amount: z
    .number()
    .int()
    .refine((v) => (TOPUP_AMOUNTS as readonly number[]).includes(v), {
      message: `must be one of ${TOPUP_AMOUNTS.join(', ')}`,
    }),
  from: endpointSchema,
});
export type PhoneTopupInput = z.infer<typeof phoneTopupSchema>;

const REJECT_TEXT: Record<PhoneTopupRejectReason, string> = {
  carrier_rejected: 'nhà mạng từ chối giao dịch',
};

const ORDER_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
/** Order code of the simulated carrier: `TU` + 8 random characters. */
export const topupOrderCode = (random: (n: number) => number = randomInt) =>
  `TU${Array.from({ length: 8 }, () => ORDER_ALPHABET[random(ORDER_ALPHABET.length)]).join('')}`;

type Getter = (...refs: DocumentReference[]) => Promise<DocumentSnapshot[]>;

/** User + wallet/jar of the top-up, read with `get` (inside or outside a transaction). */
async function loadSide(uid: string, input: PhoneTopupInput, get: Getter): Promise<Side> {
  const userRef = userDoc(uid);
  const sideRef = endpointRef(uid, input.from);
  const refs = sideRef.path === userRef.path ? [userRef] : [userRef, sideRef];
  const snaps = await get(...refs);
  const byPath = new Map(snaps.map((s) => [s.ref.path, s]));
  if (!byPath.get(userRef.path)?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
  return sideFromSnapshot(input.from, byPath.get(sideRef.path));
}

export async function phoneTopup(
  uid: string,
  input: PhoneTopupInput,
  gateway: PhoneTopupGateway,
  now: () => Date,
): Promise<TransactionDto> {
  const carrier: Carrier | null = carrierOf(input.phone);
  if (!carrier) throw new BadRequestError('unsupported_carrier', 'Unknown mobile carrier for this number');

  // Not enough money → 400 before asking the carrier, nothing recorded.
  const before = await loadSide(uid, input, (...refs) => db.getAll(...refs));
  if (before.balance < input.amount) throw new InsufficientBalanceError();
  const result = await gateway.process({ phone: input.phone, carrier, amount: input.amount });
  const at = now();

  return db.runTransaction(async (tx) => {
    const side = await loadSide(uid, input, (...refs) => tx.getAll(...refs));
    const budget =
      result.approved && side.kind === 'jar' && side.id
        ? await readBudgetForSpend(tx, uid, side.id, side.label, at)
        : null;
    const service = `Nạp tiền điện thoại ${carrier}`;
    const base = {
      type: 'phoneTopup' as const,
      title: service,
      amount: input.amount,
      direction: 'out' as const,
      source: { kind: side.kind, id: side.id, label: side.label },
      target: { kind: 'phone', id: input.phone, label: `${carrier} ${input.phone}` },
      category: 'bills',
      order: {
        originalPrice: input.amount,
        discount: 0,
        service,
        orderCode: topupOrderCode(),
        description: `Nạp ${formatVnd(input.amount)} cho ${input.phone}`,
      },
    };
    if (!result.approved) {
      return writeTransactionAndNotification(
        tx,
        uid,
        at,
        { ...base, status: 'failed', failureReason: result.reason },
        {
          title: 'Nạp tiền điện thoại thất bại',
          body: `Không nạp được ${formatVnd(input.amount)} cho ${input.phone} (${carrier}): ${REJECT_TEXT[result.reason]}.`,
        },
      );
    }
    // The balance may have changed meanwhile: check again inside the transaction.
    if (side.balance < input.amount) throw new InsufficientBalanceError();
    tx.update(side.ref, { [side.field]: side.balance - input.amount });
    const done = writeTransactionAndNotification(
      tx,
      uid,
      at,
      { ...base, status: 'success' },
      {
        title: 'Nạp tiền điện thoại thành công',
        body: `Đã nạp ${formatVnd(input.amount)} cho ${input.phone} (${carrier}) từ ${side.phrase}.`,
      },
    );
    applyBudgetSpend(tx, uid, budget, input.amount, at, done.id);
    return done;
  });
}
