/**
 * Sending money to someone else: another Smart Jars user (by account number = phone) or a bank account.
 *
 * Source: the wallet, a savings jar, or a linked card (the card is debited by the bank, app balances do
 * not change). When a bank is involved (card source or bank target) the `BankGateway` is called *before*
 * the Firestore transaction, like top-ups/withdrawals; the transaction then re-reads every balance and
 * writes either the success records or a `failed` transaction for the sender only.
 */
import type { DocumentReference, DocumentSnapshot } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, NotFoundError } from '../errors';
import type { BankGateway, BankResult } from './bank_gateway';
import { checkWithdrawable, REJECT_TEXT } from './bank_transfer_service';
import { applyBudgetSpend, readBudgetForSpend } from './budget_service';
import {
  docIdSchema,
  jarsCol,
  linkedBanksCol,
  noteSchema,
  userDoc,
  writeTransactionAndNotification,
  type TransactionDto,
  type TxParty,
} from './ledger';
import {
  createLinkedBankSchema,
  linkedBankLabel,
  linkedBankNotFound,
  maskAccount,
  toLinkedBank,
  type LinkedBank,
} from './linked_bank_service';
import { amountSchema, formatVnd } from './money';
import { phoneSchema } from './schemas';
import { sideFromSnapshot, WALLET_LABEL, type Side } from './wallet_or_jar';

const bankFields = createLinkedBankSchema.shape;

export const transferSourceSchema = z.discriminatedUnion('kind', [
  z.strictObject({ kind: z.literal('wallet') }),
  z.strictObject({ kind: z.literal('jar'), id: docIdSchema }),
  z.strictObject({ kind: z.literal('bank'), linkedBankId: docIdSchema }),
]);
export type TransferSource = z.infer<typeof transferSourceSchema>;

export const transferTargetSchema = z.discriminatedUnion('kind', [
  /** Another Smart Jars user; the account number is their phone number. */
  z.strictObject({ kind: z.literal('user'), accountNo: phoneSchema }),
  z.strictObject({
    kind: z.literal('bank'),
    bankBin: bankFields.bankBin,
    bankShortName: bankFields.bankShortName,
    accountNumber: bankFields.accountNumber,
    holderName: bankFields.holderName,
  }),
]);
export type TransferTarget = z.infer<typeof transferTargetSchema>;

export const transferSchema = z.strictObject({
  from: transferSourceSchema,
  to: transferTargetSchema,
  amount: amountSchema,
  note: noteSchema,
});
export type TransferInput = z.infer<typeof transferSchema>;

const accountsCol = () => db.collection('accounts');
const accountNotFound = () => new NotFoundError('account_not_found', 'No account with this number');
const userNotFound = () => new NotFoundError('user_not_found', 'User profile not found');

/** Where the money comes from: an app balance (wallet/jar) or a linked card. */
type Source = { kind: 'money'; side: Side } | { kind: 'card'; bank: LinkedBank };

interface Recipient {
  uid: string;
  ref: DocumentReference;
  name: string;
  accountNo: string;
  walletBalance: number;
}

interface Loaded {
  senderName: string;
  senderAccountNo: string;
  source: Source;
  /** Only for a `user` target. */
  recipient: Recipient | null;
}

type Getter = (...refs: DocumentReference[]) => Promise<DocumentSnapshot[]>;

function sourceRef(uid: string, from: TransferSource): DocumentReference {
  if (from.kind === 'wallet') return userDoc(uid);
  if (from.kind === 'jar') return jarsCol(uid).doc(from.id);
  return linkedBanksCol(uid).doc(from.linkedBankId);
}

/** Reads sender, source and recipient (already resolved to `recipientUid`) with `get`. */
async function load(
  get: Getter,
  uid: string,
  input: TransferInput,
  recipientUid: string | null,
): Promise<Loaded> {
  const senderRef = userDoc(uid);
  const srcRef = sourceRef(uid, input.from);
  const recipientRef = recipientUid ? userDoc(recipientUid) : null;
  const refs = [senderRef, srcRef, ...(recipientRef ? [recipientRef] : [])];
  const unique = [...new Map(refs.map((r) => [r.path, r])).values()];
  const snaps = await get(...unique);
  const byPath = new Map(snaps.map((s) => [s.ref.path, s]));

  const sender = byPath.get(senderRef.path);
  if (!sender?.exists) throw userNotFound();

  let source: Source;
  if (input.from.kind === 'bank') {
    const bankSnap = byPath.get(srcRef.path);
    if (!bankSnap?.exists) throw linkedBankNotFound();
    source = { kind: 'card', bank: toLinkedBank(bankSnap.id, bankSnap.data() ?? {}) };
  } else {
    source = { kind: 'money', side: sideFromSnapshot(input.from, byPath.get(srcRef.path)) };
  }

  let recipient: Recipient | null = null;
  if (recipientRef && input.to.kind === 'user') {
    const snap = byPath.get(recipientRef.path);
    if (!snap?.exists) throw accountNotFound();
    recipient = {
      uid: recipientRef.id,
      ref: recipientRef,
      name: String(snap.get('displayName') ?? ''),
      accountNo: input.to.accountNo,
      walletBalance: Number(snap.get('walletBalance') ?? 0),
    };
  }

  return {
    senderName: String(sender.get('displayName') ?? ''),
    senderAccountNo: String(sender.get('accountNo') ?? ''),
    source,
    recipient,
  };
}

/** Resolves `accounts/{accountNo}` to a uid; 404 when unknown, 400 when it is the sender. */
async function resolveRecipient(uid: string, to: TransferTarget): Promise<string | null> {
  if (to.kind !== 'user') return null;
  const snap = await accountsCol().doc(to.accountNo).get();
  const recipientUid = snap.exists ? (snap.get('uid') as string | undefined) : undefined;
  if (!recipientUid) throw accountNotFound();
  if (recipientUid === uid) throw new BadRequestError('self_transfer', 'Cannot transfer to your own account');
  return recipientUid;
}

const sourceParty = (s: Source): TxParty =>
  s.kind === 'money'
    ? { kind: s.side.kind, id: s.side.id, label: s.side.label }
    : { kind: 'bank', id: s.bank.id, label: linkedBankLabel(s.bank) };

const sourcePhrase = (s: Source) => (s.kind === 'money' ? s.side.phrase : linkedBankLabel(s.bank));

/** Asks the bank when one is involved: card source (debit the card) or bank target (send out). */
function askBank(input: TransferInput, source: Source, bankGateway: BankGateway): Promise<BankResult> | null {
  if (input.to.kind === 'bank') {
    return bankGateway.process({
      kind: 'transfer',
      amount: input.amount,
      bankBin: input.to.bankBin,
      accountMasked: maskAccount(input.to.accountNumber),
    });
  }
  if (source.kind === 'card') {
    return bankGateway.process({
      kind: 'transfer',
      amount: input.amount,
      bankBin: source.bank.bankBin,
      accountMasked: source.bank.accountMasked,
    });
  }
  return null;
}

export async function transfer(
  uid: string,
  input: TransferInput,
  bankGateway: BankGateway,
  now: () => Date,
): Promise<TransactionDto> {
  const recipientUid = await resolveRecipient(uid, input.to);
  const before = await load((...refs) => db.getAll(...refs), uid, input, recipientUid);
  if (before.source.kind === 'money') checkWithdrawable(before.source.side, input.amount);
  const result = (await askBank(input, before.source, bankGateway)) ?? { approved: true as const };
  const at = now();

  return db.runTransaction(async (tx) => {
    const loaded = await load((...refs) => tx.getAll(...refs), uid, input, recipientUid);
    const { source, recipient } = loaded;
    // Spending limit of the source jar (reads must come before the first write).
    const budget =
      result.approved && source.kind === 'money' && source.side.kind === 'jar' && source.side.id
        ? await readBudgetForSpend(tx, uid, source.side.id, source.side.label, at)
        : null;
    const amountText = formatVnd(input.amount);
    const from = sourcePhrase(source);

    // Sender side of the record, shared by success and failure.
    let base;
    let targetText: string;
    if (input.to.kind === 'user') {
      const r = recipient!;
      targetText = `${r.name} (${r.accountNo})`;
      base = {
        type: 'p2pOut' as const,
        title: `Chuyển tiền đến ${r.name}`,
        target: { kind: 'user', id: r.accountNo, label: r.name },
      };
    } else {
      const holder = input.to.holderName.toLocaleUpperCase('vi');
      const label = `${input.to.bankShortName} ${maskAccount(input.to.accountNumber)}`;
      targetText = `${holder} - ${label}`;
      base = {
        type: 'bankTransfer' as const,
        title: `Chuyển tiền đến ${holder} (${input.to.bankShortName})`,
        target: { kind: 'bank', id: input.to.bankBin, label },
      };
    }
    const senderRecord = {
      ...base,
      amount: input.amount,
      direction: 'out' as const,
      source: sourceParty(source),
      note: input.note,
    };

    if (!result.approved) {
      return writeTransactionAndNotification(
        tx,
        uid,
        at,
        { ...senderRecord, status: 'failed', failureReason: result.reason },
        {
          title: 'Chuyển tiền thất bại',
          body: `Ngân hàng từ chối chuyển ${amountText} đến ${targetText}: ${REJECT_TEXT[result.reason]}.`,
        },
      );
    }

    // Balances may have changed since the first read (or while the bank was answering): check again.
    if (source.kind === 'money') {
      checkWithdrawable(source.side, input.amount);
      tx.update(source.side.ref, { [source.side.field]: source.side.balance - input.amount });
    }
    if (recipient) {
      tx.update(recipient.ref, { walletBalance: recipient.walletBalance + input.amount });
    }

    const sent = writeTransactionAndNotification(
      tx,
      uid,
      at,
      { ...senderRecord, status: 'success' },
      { title: 'Chuyển tiền thành công', body: `Đã chuyển ${amountText} từ ${from} đến ${targetText}.` },
    );
    applyBudgetSpend(tx, uid, budget, input.amount, at, sent.id);

    if (recipient) {
      const sender = `${loaded.senderName} (${loaded.senderAccountNo})`;
      writeTransactionAndNotification(
        tx,
        recipient.uid,
        at,
        {
          type: 'p2pIn',
          title: `Nhận tiền từ ${loaded.senderName}`,
          amount: input.amount,
          direction: 'in',
          status: 'success',
          source: { kind: 'user', id: loaded.senderAccountNo, label: loaded.senderName },
          target: { kind: 'wallet', id: null, label: WALLET_LABEL },
          note: input.note,
        },
        {
          title: 'Nhận tiền',
          body: `Bạn nhận ${amountText} từ ${sender}${input.note ? `. Lời nhắn: ${input.note}` : ''}.`,
        },
      );
    }
    return sent;
  });
}
