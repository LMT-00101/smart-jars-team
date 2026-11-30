import type { DocumentSnapshot } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { BadRequestError, InsufficientBalanceError, NotFoundError } from '../errors';
import { noteSchema, userDoc, writeTransactionAndNotification, type TransactionDto } from './ledger';
import { amountSchema, formatVnd } from './money';
import { endpointRef, endpointSchema, sameEndpoint, sideFromSnapshot } from './wallet_or_jar';

export const jarTransferSchema = z.strictObject({
  from: endpointSchema,
  to: endpointSchema,
  amount: amountSchema,
  note: noteSchema,
});
export type JarTransferInput = z.infer<typeof jarTransferSchema>;

/**
 * Moves money between the wallet and jars of one user (wallet → jar, jar → jar, jar → wallet)
 * in one Firestore transaction; writes a `jarTransfer` transaction and a notification.
 */
export async function transferBetweenJars(
  uid: string,
  input: JarTransferInput,
  now: Date,
): Promise<TransactionDto> {
  if (sameEndpoint(input.from, input.to)) {
    throw new BadRequestError('same_source_target', 'Source and target must be different');
  }
  const userRef = userDoc(uid);
  const fromRef = endpointRef(uid, input.from);
  const toRef = endpointRef(uid, input.to);

  return db.runTransaction(async (tx) => {
    const jarRefs = [fromRef, toRef].filter((r) => r.path !== userRef.path);
    const snaps = await tx.getAll(userRef, ...jarRefs);
    const byPath = new Map<string, DocumentSnapshot>(snaps.map((s) => [s.ref.path, s]));
    if (!byPath.get(userRef.path)?.exists) {
      throw new NotFoundError('user_not_found', 'User profile not found');
    }
    const from = sideFromSnapshot(input.from, byPath.get(fromRef.path));
    const to = sideFromSnapshot(input.to, byPath.get(toRef.path));

    if (from.balance < input.amount) throw new InsufficientBalanceError();
    tx.update(from.ref, { [from.field]: from.balance - input.amount });
    tx.update(to.ref, { [to.field]: to.balance + input.amount });

    return writeTransactionAndNotification(
      tx,
      uid,
      now,
      {
        type: 'jarTransfer',
        title: `Chuyển từ ${from.phrase} sang ${to.phrase}`,
        amount: input.amount,
        direction: 'internal',
        status: 'success',
        source: { kind: from.kind, id: from.id, label: from.label },
        target: { kind: to.kind, id: to.id, label: to.label },
        note: input.note,
      },
      {
        title: 'Chuyển hũ thành công',
        body: `Đã chuyển ${formatVnd(input.amount)} từ ${from.phrase} sang ${to.phrase}.`,
      },
    );
  });
}
