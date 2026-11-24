/**
 * DEV ONLY. Since Phase 3 money comes in through POST /topups (linked bank); this script is kept as a
 * shortcut for development and must not be used on demo / grading data.
 *
 * Adds money to the wallet of an existing user, bypassing the bank.
 *
 * Usage (credentials from backend/.env or GOOGLE_APPLICATION_CREDENTIALS):
 *   npm run seed -- <phone> <amount>      e.g. npm run seed -- 0912345678 1000000
 * You must type the project id to confirm. In one Firestore transaction it raises `walletBalance`
 * and writes a `topup` transaction + notification, like a real money operation.
 */
import '../src/config/load_env_file';
import { createInterface } from 'node:readline/promises';
import { db, firebaseApp } from '../src/config/firebase';
import { userDoc, writeTransactionAndNotification } from '../src/services/ledger';
import { amountSchema, formatVnd } from '../src/services/money';
import { phoneSchema } from '../src/services/schemas';

async function main(): Promise<void> {
  const [phoneArg, amountArg] = process.argv.slice(2);
  const phone = phoneSchema.safeParse(phoneArg);
  const amount = amountSchema.safeParse(Number(amountArg));
  if (!phone.success || !amount.success) {
    console.error('Usage: npm run seed -- <phone 0xxxxxxxxx> <amount in dong, integer > 0>');
    process.exitCode = 1;
    return;
  }

  const target = firebaseApp.options.projectId;
  const emulator = process.env.FIRESTORE_EMULATOR_HOST ? ' [EMULATOR]' : '';
  const account = await db.collection('accounts').doc(phone.data).get();
  const uid = account.get('uid') as string | undefined;
  if (!uid) {
    console.error(`No user with phone ${phone.data} in ${target}${emulator}.`);
    process.exitCode = 1;
    return;
  }

  console.warn('DEV ONLY: real top-ups go through POST /api/v1/topups.');
  console.log(`Add ${formatVnd(amount.data)} to the wallet of ${phone.data} (uid ${uid}) in ${target}${emulator}.`);
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  const answer = (await rl.question('Type the project id to confirm: ')).trim();
  rl.close();
  if (answer !== target) {
    console.log('Aborted: project id does not match.');
    process.exitCode = 1;
    return;
  }

  const now = new Date();
  const balance = await db.runTransaction(async (tx) => {
    const snap = await tx.get(userDoc(uid));
    if (!snap.exists) throw new Error(`users/${uid} does not exist`);
    const next = Number(snap.get('walletBalance') ?? 0) + amount.data;
    tx.update(userDoc(uid), { walletBalance: next });
    writeTransactionAndNotification(
      tx,
      uid,
      now,
      {
        type: 'topup',
        title: 'Tiền thử (seed)',
        amount: amount.data,
        direction: 'in',
        status: 'success',
        source: { kind: 'bank', id: null, label: 'Tiền thử' },
        target: { kind: 'wallet', id: null, label: 'Ví' },
      },
      { title: 'Nạp tiền thành công', body: `Ví được cộng ${formatVnd(amount.data)} (tiền thử).` },
    );
    return next;
  });
  console.log(`Done. Wallet balance: ${formatVnd(balance)}`);
}

main().catch((err: unknown) => {
  console.error(err);
  process.exitCode = 1;
});
