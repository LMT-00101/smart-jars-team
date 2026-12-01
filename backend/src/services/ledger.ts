/**
 * Shared pieces of money operations: document references, the transaction/notification
 * records written inside a Firestore transaction, and their API representation.
 */
import { Timestamp, type DocumentData, type Transaction as FirestoreTx } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { toIso } from './timestamps';
import { generateTxCode } from './tx_code';

export const usersCol = () => db.collection('users');
export const userDoc = (uid: string) => usersCol().doc(uid);
export const jarsCol = (uid: string) => userDoc(uid).collection('jars');
export const transactionsCol = (uid: string) => userDoc(uid).collection('transactions');
export const notificationsCol = (uid: string) => userDoc(uid).collection('notifications');
export const linkedBanksCol = (uid: string) => userDoc(uid).collection('linkedBanks');
export const receiptsCol = (uid: string) => userDoc(uid).collection('receipts');
/** Monthly spending limit per jar; the document id is the jar id. */
export const budgetsCol = (uid: string) => userDoc(uid).collection('budgets');
/** The monthly plan (income + percent per jar): `users/{uid}/plan/current`. */
export const planDoc = (uid: string) => userDoc(uid).collection('plan').doc('current');

/** Firestore auto-ids are 20 alphanumerics; this also rejects `/` so ids cannot escape the collection. */
export const docIdSchema = z.string().regex(/^[A-Za-z0-9_-]{1,128}$/, 'Invalid id');

export type TxType =
  | 'topup'
  | 'withdraw'
  | 'jarTransfer'
  | 'expense'
  | 'p2pOut'
  | 'p2pIn'
  | 'bankTransfer'
  | 'phoneTopup';
export type TxDirection = 'in' | 'out' | 'internal';
export type TxStatus = 'success' | 'failed' | 'refundRequested';

/** One side of a transaction. `kind`: wallet | jar | bank | user | merchant ... */
export interface TxParty {
  kind: string;
  id: string | null;
  label: string;
}

/** Purchase details of a transaction made from a receipt (or a phone top-up). */
export interface TxOrder {
  /** Price before discount. */
  originalPrice: number;
  discount: number;
  service: string | null;
  orderCode: string | null;
  description: string | null;
}

export interface NewTransaction {
  type: TxType;
  title: string;
  amount: number;
  direction: TxDirection;
  status: TxStatus;
  source: TxParty;
  target: TxParty;
  category?: string | null;
  note?: string | null;
  receiptId?: string | null;
  /** Why a `failed` transaction failed (English code, e.g. `bank_limit_exceeded`). */
  failureReason?: string | null;
  order?: TxOrder | null;
  /** Defaults to `now`; an expense may be dated earlier (`spentAt`). */
  createdAt?: Date;
}

export interface NewNotification {
  title: string;
  body: string;
}

export interface TransactionDto {
  id: string;
  code: string;
  type: TxType;
  title: string;
  amount: number;
  direction: TxDirection;
  status: TxStatus;
  createdAt: string | null;
  source: TxParty;
  target: TxParty;
  category: string | null;
  note: string | null;
  receiptId: string | null;
  failureReason: string | null;
  order: TxOrder | null;
  /** Set when the user asked for a refund/cancellation (status `refundRequested`). */
  refundRequestedAt: string | null;
  refundReason: string | null;
}

export function toTransaction(id: string, data: DocumentData): TransactionDto {
  return {
    id,
    code: String(data.code ?? ''),
    type: data.type as TxType,
    title: String(data.title ?? ''),
    amount: Number(data.amount ?? 0),
    direction: data.direction as TxDirection,
    status: data.status as TxStatus,
    createdAt: toIso(data.createdAt),
    source: data.source as TxParty,
    target: data.target as TxParty,
    category: (data.category as string | null | undefined) ?? null,
    note: (data.note as string | null | undefined) ?? null,
    receiptId: (data.receiptId as string | null | undefined) ?? null,
    failureReason: (data.failureReason as string | null | undefined) ?? null,
    order: (data.order as TxOrder | null | undefined) ?? null,
    refundRequestedAt: toIso(data.refundRequestedAt),
    refundReason: (data.refundReason as string | null | undefined) ?? null,
  };
}

/**
 * Inside a Firestore transaction: creates `users/{uid}/transactions/{id}` and a matching unread
 * notification. Call after all reads of the transaction. Returns the transaction as sent by the API.
 */
export function writeTransactionAndNotification(
  tx: FirestoreTx,
  uid: string,
  now: Date,
  record: NewTransaction,
  notification: NewNotification,
): TransactionDto {
  const transaction = writeTransaction(tx, uid, now, record);
  tx.create(notificationsCol(uid).doc(), {
    title: notification.title,
    body: notification.body,
    read: false,
    createdAt: Timestamp.fromDate(now),
    txId: transaction.id,
  });
  return transaction;
}

/** Inside a Firestore transaction: creates only `users/{uid}/transactions/{id}` (no notification). */
export function writeTransaction(
  tx: FirestoreTx,
  uid: string,
  now: Date,
  record: NewTransaction,
): TransactionDto {
  const txRef = transactionsCol(uid).doc();
  const data = {
    code: generateTxCode(now),
    type: record.type,
    title: record.title,
    amount: record.amount,
    direction: record.direction,
    status: record.status,
    createdAt: Timestamp.fromDate(record.createdAt ?? now),
    source: record.source,
    target: record.target,
    category: record.category ?? null,
    note: record.note ?? null,
    receiptId: record.receiptId ?? null,
    failureReason: record.failureReason ?? null,
    order: record.order ?? null,
  };
  tx.create(txRef, data);
  return toTransaction(txRef.id, data);
}

/** Optional free-text note: trimmed, empty → absent. */
export const noteSchema = z
  .string()
  .trim()
  .max(200)
  .transform((v) => (v.length > 0 ? v : undefined))
  .optional();
