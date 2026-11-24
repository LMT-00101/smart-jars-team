/**
 * A place money can sit in: the wallet (money not yet put into a jar) or one jar.
 * Shared by jar transfers, top-ups and withdrawals.
 */
import type { DocumentReference, DocumentSnapshot } from 'firebase-admin/firestore';
import { z } from 'zod';
import { NotFoundError } from '../errors';
import { docIdSchema, jarsCol, userDoc } from './ledger';

export const endpointSchema = z.discriminatedUnion('kind', [
  z.strictObject({ kind: z.literal('wallet') }),
  z.strictObject({ kind: z.literal('jar'), id: docIdSchema }),
]);
export type MoneyEndpoint = z.infer<typeof endpointSchema>;

/** Label of the wallet (money in the app not yet put into a jar). */
export const WALLET_LABEL = 'Ví';

export interface Side {
  kind: 'wallet' | 'jar';
  id: string | null;
  label: string;
  /** "Ví" or "hũ <name>", used in titles. */
  phrase: string;
  ref: DocumentReference;
  field: 'walletBalance' | 'balance';
  balance: number;
  /** Jars only: whether it is a savings jar (false for the wallet). */
  isSavings: boolean;
}

export const sameEndpoint = (a: MoneyEndpoint, b: MoneyEndpoint) =>
  a.kind === b.kind && (a.kind === 'wallet' || (b.kind === 'jar' && a.id === b.id));

/** Document holding the balance of `e`: the user document for the wallet, else the jar document. */
export const endpointRef = (uid: string, e: MoneyEndpoint): DocumentReference =>
  e.kind === 'wallet' ? userDoc(uid) : jarsCol(uid).doc(e.id);

/** Builds the side of `e` from an already-read snapshot (`jar_not_found` when missing). */
export function sideFromSnapshot(e: MoneyEndpoint, snap: DocumentSnapshot | undefined): Side {
  if (!snap?.exists) throw new NotFoundError('jar_not_found', 'Jar not found');
  if (e.kind === 'wallet') {
    return {
      kind: 'wallet',
      id: null,
      label: WALLET_LABEL,
      phrase: WALLET_LABEL,
      ref: snap.ref,
      field: 'walletBalance',
      balance: Number(snap.get('walletBalance') ?? 0),
      isSavings: false,
    };
  }
  const name = String(snap.get('name') ?? '');
  return {
    kind: 'jar',
    id: e.id,
    label: name,
    phrase: `hũ ${name}`,
    ref: snap.ref,
    field: 'balance',
    balance: Number(snap.get('balance') ?? 0),
    isSavings: Boolean(snap.get('isSavings')),
  };
}
