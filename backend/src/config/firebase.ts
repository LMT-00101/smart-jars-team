import { readFileSync } from 'node:fs';
import { applicationDefault, cert, getApps, initializeApp, type App } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { env } from './env';

interface ServiceAccountJson {
  project_id: string;
  client_email: string;
  private_key: string;
}

function parseCredentials(raw: string): ServiceAccountJson {
  try {
    return JSON.parse(raw) as ServiceAccountJson;
  } catch {
    throw new Error('FIREBASE_CREDENTIALS_JSON is not valid JSON');
  }
}

function initFirebase(): App {
  const existing = getApps()[0];
  if (existing) return existing;

  if (env.FIREBASE_CREDENTIALS_JSON) {
    const sa = parseCredentials(env.FIREBASE_CREDENTIALS_JSON);
    return initializeApp({
      credential: cert({
        projectId: sa.project_id,
        clientEmail: sa.client_email,
        privateKey: sa.private_key,
      }),
      projectId: sa.project_id,
    });
  }

  // Emulators (tests): no credentials needed, only a project id.
  if (env.FIRESTORE_EMULATOR_HOST || env.FIREBASE_AUTH_EMULATOR_HOST) {
    return initializeApp({ projectId: env.GCLOUD_PROJECT ?? 'demo-smartjars' });
  }

  // Local development with GOOGLE_APPLICATION_CREDENTIALS pointing to a key file.
  const keyFile = env.GOOGLE_APPLICATION_CREDENTIALS;
  const projectId = keyFile ? parseCredentials(readFileSync(keyFile, 'utf8')).project_id : undefined;
  return initializeApp({ credential: applicationDefault(), projectId });
}

export const firebaseApp = initFirebase();
export const db = getFirestore(firebaseApp);
export const auth = getAuth(firebaseApp);
