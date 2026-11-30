import { createHash } from 'node:crypto';
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { ConflictError, NotFoundError } from '../errors';
import { linkedBanksCol, userDoc } from './ledger';
import { toIso } from './timestamps';

/** At most this many linked cards/accounts per user. */
export const MAX_LINKED_BANKS = 10;

export const createLinkedBankSchema = z.strictObject({
  /** VietQR bank BIN (6 digits), e.g. 970436 = Vietcombank. */
  bankBin: z.string().regex(/^\d{6}$/, 'bankBin must be 6 digits'),
  bankShortName: z.string().trim().min(1).max(50),
  logo: z
    .url({ protocol: /^https$/ })
    .max(500)
    .optional(),
  /** Full account/card number; only its last 4 digits are stored. */
  accountNumber: z.string().regex(/^\d{6,19}$/, 'accountNumber must be 6–19 digits'),
  holderName: z.string().trim().min(1).max(50),
});
export type CreateLinkedBankInput = z.infer<typeof createLinkedBankSchema>;

export interface LinkedBank {
  id: string;
  bankBin: string;
  bankShortName: string;
  logo: string | null;
  accountMasked: string;
  holderName: string;
  createdAt: string | null;
}

export function toLinkedBank(id: string, data: DocumentData): LinkedBank {
  return {
    id,
    bankBin: String(data.bankBin ?? ''),
    bankShortName: String(data.bankShortName ?? ''),
    logo: (data.logo as string | null | undefined) ?? null,
    accountMasked: String(data.accountMasked ?? ''),
    holderName: String(data.holderName ?? ''),
    createdAt: toIso(data.createdAt),
  };
}

/** `'0123456789'` → `'****6789'`. */
export const maskAccount = (accountNumber: string) => `****${accountNumber.slice(-4)}`;

/** Label of a linked bank in transactions: `'Vietcombank ****6789'`. */
export const linkedBankLabel = (bank: LinkedBank) => `${bank.bankShortName} ${bank.accountMasked}`;

/** Same bank + account number → same document id, so linking twice is detected without storing the number. */
export const linkedBankId = (bankBin: string, accountNumber: string) =>
  createHash('sha256').update(`${bankBin}:${accountNumber}`).digest('hex').slice(0, 20);

const userNotFound = () => new NotFoundError('user_not_found', 'User profile not found');
export const linkedBankNotFound = () => new NotFoundError('linked_bank_not_found', 'Linked bank not found');

export async function listLinkedBanks(uid: string): Promise<LinkedBank[]> {
  const [userSnap, banksSnap] = await Promise.all([
    userDoc(uid).get(),
    linkedBanksCol(uid).orderBy('createdAt').get(),
  ]);
  if (!userSnap.exists) throw userNotFound();
  return banksSnap.docs.map((d) => toLinkedBank(d.id, d.data()));
}

export async function createLinkedBank(uid: string, input: CreateLinkedBankInput, now: Date): Promise<LinkedBank> {
  const ref = linkedBanksCol(uid).doc(linkedBankId(input.bankBin, input.accountNumber));
  return db.runTransaction(async (tx) => {
    const [userSnap, existing, all] = await Promise.all([
      tx.get(userDoc(uid)),
      tx.get(ref),
      tx.get(linkedBanksCol(uid)),
    ]);
    if (!userSnap.exists) throw userNotFound();
    if (existing.exists) {
      throw new ConflictError('bank_already_linked', 'This bank account is already linked');
    }
    if (all.size >= MAX_LINKED_BANKS) {
      throw new ConflictError('linked_bank_limit', `At most ${MAX_LINKED_BANKS} linked banks`);
    }
    const data = {
      bankBin: input.bankBin,
      bankShortName: input.bankShortName,
      logo: input.logo ?? null,
      accountMasked: maskAccount(input.accountNumber),
      holderName: input.holderName.toLocaleUpperCase('vi'),
      createdAt: Timestamp.fromDate(now),
    };
    tx.create(ref, data);
    return toLinkedBank(ref.id, data);
  });
}

export async function deleteLinkedBank(uid: string, id: string): Promise<void> {
  const ref = linkedBanksCol(uid).doc(id);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw linkedBankNotFound();
    tx.delete(ref);
  });
}
