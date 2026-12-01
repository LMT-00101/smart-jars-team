import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, NotFoundError } from '../errors';
import { docIdSchema, jarsCol, notificationsCol, userDoc, writeTransaction, type TransactionDto } from './ledger';
import { formatVnd } from './money';

export const MAX_SWEEP_JARS = 20;
export const SWEEP_NOTE = 'Gom tiền về Ví';

export const sweepSchema = z.strictObject({
  jarIds: z
    .array(docIdSchema)
    .min(1)
    .max(MAX_SWEEP_JARS)
    .refine((ids) => new Set(ids).size === ids.length, 'jarIds must not repeat'),
});
export type SweepInput = z.infer<typeof sweepSchema>;

export interface SweepResult {
  /** Money moved into the wallet. */
  total: number;
  items: { jarId: string; jarName: string; amount: number }[];
  /** One internal jarTransfer (jar → wallet) per jar that had money. */
  transactions: TransactionDto[];
}

/**
 * Moves the whole balance of each given jar into the wallet, in ONE Firestore transaction: wallet + total,
 * each jar → 0, one `jarTransfer` (internal) per jar with money and one summary notification. Jars with a
 * balance of 0 are skipped. A jar that is not the user's → 404 and nothing changes; nothing to move → 400.
 * Not spending ("Tổng chi" and the plan counters are untouched).
 */
export async function sweepJars(uid: string, input: SweepInput, now: Date): Promise<SweepResult> {
  const userRef = userDoc(uid);
  const jarRefs = input.jarIds.map((id) => jarsCol(uid).doc(id));

  return db.runTransaction(async (tx) => {
    const [userSnap, ...jarSnaps] = await tx.getAll(userRef, ...jarRefs);
    if (!userSnap?.exists) throw new NotFoundError('user_not_found', 'User profile not found');
    if (jarSnaps.some((s) => !s.exists)) throw new NotFoundError('jar_not_found', 'Jar not found');

    const full = jarSnaps
      .map((s) => ({ ref: s.ref, id: s.id, name: String(s.get('name') ?? ''), balance: Number(s.get('balance') ?? 0) }))
      .filter((j) => j.balance > 0);
    if (full.length === 0) throw new BadRequestError('nothing_to_sweep', 'The selected jars are empty');

    const total = full.reduce((sum, j) => sum + j.balance, 0);
    const wallet = Number(userSnap.get('walletBalance') ?? 0);
    tx.update(userRef, { walletBalance: wallet + total });

    const transactions: TransactionDto[] = [];
    for (const jar of full) {
      tx.update(jar.ref, { balance: 0 });
      transactions.push(
        writeTransaction(tx, uid, now, {
          type: 'jarTransfer',
          title: `Chuyển từ hũ ${jar.name} sang Ví`,
          amount: jar.balance,
          direction: 'internal',
          status: 'success',
          source: { kind: 'jar', id: jar.id, label: jar.name },
          target: { kind: 'wallet', id: null, label: 'Ví' },
          note: SWEEP_NOTE,
        }),
      );
    }
    tx.create(notificationsCol(uid).doc(), {
      title: 'Đã gom tiền về Ví',
      body: `Đã gom ${formatVnd(total)} từ ${full.length} hũ về Ví.`,
      read: false,
      createdAt: Timestamp.fromDate(now),
      txId: null,
    });
    return {
      total,
      items: full.map((j) => ({ jarId: j.id, jarName: j.name, amount: j.balance })),
      transactions,
    };
  });
}
