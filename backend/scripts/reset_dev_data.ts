/**
 * DANGER: deletes ALL Firebase Auth users and the Firestore collections
 * `users` (recursively), `accounts` and `phoneVerifications` of the configured project.
 *
 * Usage (credentials from backend/.env or GOOGLE_APPLICATION_CREDENTIALS):
 *   npm run reset-dev
 * You must type the project id to confirm. Intended for test data only.
 */
import '../src/config/load_env_file';
import { createInterface } from 'node:readline/promises';
import { auth, db, firebaseApp } from '../src/config/firebase';

const COLLECTIONS = ['users', 'accounts', 'phoneVerifications'];

async function deleteAllAuthUsers(): Promise<number> {
  let deleted = 0;
  let pageToken: string | undefined;
  do {
    const page = await auth.listUsers(1000, pageToken);
    const uids = page.users.map((u) => u.uid);
    if (uids.length > 0) {
      const result = await auth.deleteUsers(uids);
      deleted += result.successCount;
      for (const e of result.errors) console.error(`  failed to delete ${uids[e.index]}: ${e.error.message}`);
    }
    pageToken = page.pageToken;
  } while (pageToken);
  return deleted;
}

async function main(): Promise<void> {
  const target = firebaseApp.options.projectId;
  if (!target) {
    console.error('Cannot determine the Firebase project id; set FIREBASE_CREDENTIALS_JSON or GOOGLE_APPLICATION_CREDENTIALS.');
    process.exitCode = 1;
    return;
  }
  const emulator = process.env.FIRESTORE_EMULATOR_HOST ? ' [EMULATOR]' : '';
  console.log(`This deletes ALL auth users and collections ${COLLECTIONS.join(', ')} in ${target}${emulator}.`);

  const rl = createInterface({ input: process.stdin, output: process.stdout });
  const answer = (await rl.question('Type the project id to confirm: ')).trim();
  rl.close();
  if (answer !== target) {
    console.log('Aborted: project id does not match.');
    process.exitCode = 1;
    return;
  }

  console.log(`Auth users deleted: ${await deleteAllAuthUsers()}`);
  for (const name of COLLECTIONS) {
    const count = (await db.collection(name).count().get()).data().count;
    await db.recursiveDelete(db.collection(name));
    console.log(`Collection ${name}: ${count} top-level documents deleted (with subcollections)`);
  }
}

main().catch((err: unknown) => {
  console.error(err);
  process.exitCode = 1;
});
