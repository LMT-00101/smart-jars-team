/**
 * Top-ups (linked bank → wallet/jar) and withdrawals (wallet/savings jar → linked bank) through the
 * `BankGateway`. The bank answers after 1–2 seconds, so it is called *before* the Firestore transaction
 * (a transaction must not wait on it); the transaction then re-reads everything and writes either a
 * `success` transaction with the new balance or a `failed` transaction without touching any balance.
 */
import type { DocumentReference, DocumentSnapshot } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, InsufficientBalanceError, NotFoundError } from '../errors';
import { BANK_TX_LIMIT, type BankGateway, type BankRejectReason } from './bank_gateway';
import {
  docIdSchema,
  linkedBanksCol,
  noteSchema,
  userDoc,
  writeTransactionAndNotification,
  type TransactionDto,
} from './ledger';
import { linkedBankLabel, linkedBankNotFound, toLinkedBank, type LinkedBank } from './linked_bank_service';
import { amountSchema, formatVnd } from './money';
import { endpointRef, endpointSchema, sideFromSnapshot, type MoneyEndpoint, type Side } from './wallet_or_jar';

export const topupSchema = z.strictObject({
  linkedBankId: docIdSchema,
  to: endpointSchema,
  amount: amountSchema,
  note: noteSchema,
});
export type TopupInput = z.infer<typeof topupSchema>;

export const withdrawalSchema = z.strictObject({
  from: endpointSchema,
  linkedBankId: docIdSchema,
  amount: amountSchema,
  note: noteSchema,
});
export type WithdrawalInput = z.infer<typeof withdrawalSchema>;

export const REJECT_TEXT: Record<BankRejectReason, string> = {
  bank_limit_exceeded: `vượt hạn mức ${formatVnd(BANK_TX_LIMIT)}/giao dịch`,
};

interface Loaded {
  bank: LinkedBank;
  side: Side;
}

type Getter = (...refs: DocumentReference[]) => Promise<DocumentSnapshot[]>;

/** Reads user, linked bank and wallet/jar with `get` (inside or outside a transaction). */
async function load(get: Getter, uid: string, linkedBankId: string, endpoint: MoneyEndpoint): Promise<Loaded> {
  const userRef = userDoc(uid);
  const bankRef = linkedBanksCol(uid).doc(linkedBankId);
  const sideRef = endpointRef(uid, endpoint);
  const refs = sideRef.path === userRef.path ? [userRef, bankRef] : [userRef, bankRef, sideRef];
  const snaps = await get(...refs);
  const byPath = new Map(snaps.map((s) => [s.ref.path, s]));
  if (!byPath.get(userRef.path)?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
  const bankSnap = byPath.get(bankRef.path);
  if (!bankSnap?.exists) throw linkedBankNotFound();
  return {
    bank: toLinkedBank(bankSnap.id, bankSnap.data() ?? {}),
    side: sideFromSnapshot(endpoint, byPath.get(sideRef.path)),
  };
}

const readNow: Getter = (...refs) => db.getAll(...refs);

export function checkWithdrawable(side: Side, amount: number): void {
  if (side.kind === 'jar' && !side.isSavings) {
    throw new BadRequestError('jar_not_savings', 'Money can only leave the app from the wallet or a savings jar');
  }
  if (side.balance < amount) throw new InsufficientBalanceError();
}

/** Linked bank → wallet or any jar. A bank rejection is recorded as a `failed` transaction. */
export async function topup(
  uid: string,
  input: TopupInput,
  bankGateway: BankGateway,
  now: () => Date,
): Promise<TransactionDto> {
  const before = await load(readNow, uid, input.linkedBankId, input.to);
  const result = await bankGateway.process({
    kind: 'topup',
    amount: input.amount,
    bankBin: before.bank.bankBin,
    accountMasked: before.bank.accountMasked,
  });
  const at = now();

  return db.runTransaction(async (tx) => {
    const { bank, side } = await load((...refs) => tx.getAll(...refs), uid, input.linkedBankId, input.to);
    const base = {
      type: 'topup' as const,
      title: `Nạp tiền vào ${side.phrase} từ ${bank.bankShortName}`,
      amount: input.amount,
      direction: 'in' as const,
      source: { kind: 'bank', id: bank.id, label: linkedBankLabel(bank) },
      target: { kind: side.kind, id: side.id, label: side.label },
      note: input.note,
    };
    if (!result.approved) {
      return writeTransactionAndNotification(
        tx,
        uid,
        at,
        { ...base, status: 'failed', failureReason: result.reason },
        {
          title: 'Nạp tiền thất bại',
          body: `Ngân hàng từ chối nạp ${formatVnd(input.amount)} vào ${side.phrase}: ${REJECT_TEXT[result.reason]}.`,
        },
      );
    }
    tx.update(side.ref, { [side.field]: side.balance + input.amount });
    return writeTransactionAndNotification(
      tx,
      uid,
      at,
      { ...base, status: 'success' },
      {
        title: 'Nạp tiền thành công',
        body: `Đã nạp ${formatVnd(input.amount)} vào ${side.phrase} từ ${linkedBankLabel(bank)}.`,
      },
    );
  });
}

/**
 * Wallet or savings jar → linked bank. Wrong jar / not enough money → 400 before the bank is asked
 * (nothing recorded); a bank rejection is recorded as a `failed` transaction.
 */
export async function withdraw(
  uid: string,
  input: WithdrawalInput,
  bankGateway: BankGateway,
  now: () => Date,
): Promise<TransactionDto> {
  const before = await load(readNow, uid, input.linkedBankId, input.from);
  checkWithdrawable(before.side, input.amount);
  const result = await bankGateway.process({
    kind: 'withdraw',
    amount: input.amount,
    bankBin: before.bank.bankBin,
    accountMasked: before.bank.accountMasked,
  });
  const at = now();

  return db.runTransaction(async (tx) => {
    const { bank, side } = await load((...refs) => tx.getAll(...refs), uid, input.linkedBankId, input.from);
    const base = {
      type: 'withdraw' as const,
      title: `Rút tiền từ ${side.phrase} về ${bank.bankShortName}`,
      amount: input.amount,
      direction: 'out' as const,
      source: { kind: side.kind, id: side.id, label: side.label },
      target: { kind: 'bank', id: bank.id, label: linkedBankLabel(bank) },
      note: input.note,
    };
    if (!result.approved) {
      return writeTransactionAndNotification(
        tx,
        uid,
        at,
        { ...base, status: 'failed', failureReason: result.reason },
        {
          title: 'Rút tiền thất bại',
          body: `Ngân hàng từ chối rút ${formatVnd(input.amount)} từ ${side.phrase}: ${REJECT_TEXT[result.reason]}.`,
        },
      );
    }
    // The balance may have changed while the bank was answering: check again.
    checkWithdrawable(side, input.amount);
    tx.update(side.ref, { [side.field]: side.balance - input.amount });
    return writeTransactionAndNotification(
      tx,
      uid,
      at,
      { ...base, status: 'success' },
      {
        title: 'Rút tiền thành công',
        body: `Đã rút ${formatVnd(input.amount)} từ ${side.phrase} về ${linkedBankLabel(bank)}.`,
      },
    );
  });
}
