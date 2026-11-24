/**
 * Helpers for tests running under `firebase emulators:exec` (Auth + Firestore emulators).
 * The emulator sets FIREBASE_AUTH_EMULATOR_HOST, FIRESTORE_EMULATOR_HOST and GCLOUD_PROJECT.
 */
import type { Express } from 'express';
import request from 'supertest';
import { db } from '../src/config/firebase';
import { authEmailForPhone } from '../src/services/auth_identity';
import { MockBankGateway, type BankRequest } from '../src/services/bank_gateway';
import type { Clock } from '../src/services/clock';

function requireEnv(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(`${name} is not set. Run tests with "npm test" (starts the Firebase emulators).`);
  }
  return value;
}

const projectId = () => process.env.GCLOUD_PROJECT ?? 'demo-smartjars';

/** Creates a user in the Auth emulator with the given email and returns its ID token and uid. */
export async function createAuthUser(email: string, password = 'secret123'): Promise<{ idToken: string; uid: string }> {
  const host = requireEnv('FIREBASE_AUTH_EMULATOR_HOST');
  const res = await fetch(
    `http://${host}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  );
  if (!res.ok) throw new Error(`signUp failed: ${res.status} ${await res.text()}`);
  const body = (await res.json()) as { idToken: string; localId: string };
  return { idToken: body.idToken, uid: body.localId };
}

/** Creates the internal Firebase account of a phone number (`<phone>@smartjars.example.com`). */
export function createPhoneUser(phone: string): Promise<{ idToken: string; uid: string }> {
  return createAuthUser(authEmailForPhone(phone));
}

/** Runs the OTP flow (request → verify with the demo code) for `phone`. */
export async function verifyPhone(app: Express, phone: string): Promise<void> {
  const sent = await request(app).post('/api/v1/auth/otp/request').send({ phone }).expect(200);
  await request(app)
    .post('/api/v1/auth/otp/verify')
    .send({ phone, code: sent.body.demoCode })
    .expect(200);
}

/** A controllable clock: `clock.now` can be moved with `advance`. */
export function fakeClock(start = new Date('2026-11-21T10:00:00Z')): Clock & { advance(ms: number): void } {
  let current = start.getTime();
  const clock = (() => new Date(current)) as Clock & { advance(ms: number): void };
  clock.advance = (ms: number) => {
    current += ms;
  };
  return clock;
}

/** Deletes all Firestore documents and Auth users in the emulators. */
export async function resetEmulators(): Promise<void> {
  const firestoreHost = requireEnv('FIRESTORE_EMULATOR_HOST');
  const authHost = requireEnv('FIREBASE_AUTH_EMULATOR_HOST');
  await Promise.all([
    fetch(
      `http://${firestoreHost}/emulator/v1/projects/${projectId()}/databases/(default)/documents`,
      { method: 'DELETE' },
    ),
    fetch(`http://${authHost}/emulator/v1/projects/${projectId()}/accounts`, { method: 'DELETE' }),
  ]);
}

/** Signs up `phone` completely (Auth account + OTP + POST /users) and returns its ID token and uid. */
export async function registerUser(
  app: Express,
  phone: string,
  displayName = 'Người dùng thử',
): Promise<{ idToken: string; uid: string }> {
  const user = await createPhoneUser(phone);
  await verifyPhone(app, phone);
  await request(app)
    .post('/api/v1/users')
    .set('Authorization', `Bearer ${user.idToken}`)
    .send({ displayName, phone, email: `${phone}@gmail.com` })
    .expect(201);
  return user;
}

/** Writes balances straight into the emulator (test setup only; the API never allows this). */
export async function setBalances(
  uid: string,
  balances: { wallet?: number; jars?: Record<string, number> },
): Promise<void> {
  const userRef = db.collection('users').doc(uid);
  const batch = db.batch();
  if (balances.wallet !== undefined) batch.update(userRef, { walletBalance: balances.wallet });
  for (const [jarId, balance] of Object.entries(balances.jars ?? {})) {
    batch.update(userRef.collection('jars').doc(jarId), { balance });
  }
  await batch.commit();
}

/** Current wallet balance and jar balances (by jar id) read from the emulator. */
export async function readBalances(uid: string): Promise<{ wallet: number; jars: Record<string, number> }> {
  const userRef = db.collection('users').doc(uid);
  const [user, jars] = await Promise.all([userRef.get(), userRef.collection('jars').get()]);
  return {
    wallet: Number(user.get('walletBalance') ?? 0),
    jars: Object.fromEntries(jars.docs.map((d) => [d.id, Number(d.get('balance') ?? 0)])),
  };
}

/** Mock bank without the 1–2 s delay; `requests` records every call. */
export function instantBank(): MockBankGateway & { requests: BankRequest[] } {
  const gateway = new MockBankGateway({ delayMs: () => 0 }) as MockBankGateway & { requests: BankRequest[] };
  gateway.requests = [];
  const process = gateway.process.bind(gateway);
  gateway.process = (req: BankRequest) => {
    gateway.requests.push(req);
    return process(req);
  };
  return gateway;
}

/** Links a test card (Vietcombank) through the API and returns its id. */
export async function linkBank(app: Express, idToken: string, accountNumber = '0123456789'): Promise<string> {
  const res = await request(app)
    .post('/api/v1/linked-banks')
    .set('Authorization', `Bearer ${idToken}`)
    .send({ bankBin: '970436', bankShortName: 'Vietcombank', accountNumber, holderName: 'Nguyen Van A' })
    .expect(201);
  return res.body.id as string;
}

/** Base64 of fake image bytes with a real JPEG (or PNG) signature; OCR is mocked, so content does not matter. */
export function fakeImageBase64(bytes = 200, type: 'jpeg' | 'png' = 'jpeg'): string {
  const signature = type === 'jpeg' ? [0xff, 0xd8, 0xff, 0xe0] : [0x89, 0x50, 0x4e, 0x47];
  const data = Buffer.alloc(Math.max(bytes, signature.length), 0x11);
  signature.forEach((b, i) => (data[i] = b));
  return data.toString('base64');
}

/** A Gemini-like answer for a readable receipt (goes through normalizeOcrOutput). */
export const sampleOcrAnswer = {
  isReceipt: true,
  merchant: 'Highlands Coffee',
  purchasedAt: '2026-11-20',
  total: 95000,
  subtotal: 105000,
  discount: 10000,
  items: [
    { name: 'Phin Sữa Đá', qty: 2, unitPrice: 35000, amount: 70000 },
    { name: 'Bánh mì que', qty: 1, unitPrice: 35000, amount: 35000 },
  ],
  category: 'food',
  rawText: 'HIGHLANDS COFFEE\nPhin Sua Da x2 70.000\nBanh mi que 35.000\nTong 95.000',
};
