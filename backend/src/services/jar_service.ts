import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { ConflictError, NotFoundError } from '../errors';
import { budgetsCol, jarsCol, planDoc, userDoc } from './ledger';
import { prepareSavingsToggle, removeJarFromPlan } from './plan_service';
import { toIso } from './timestamps';

/** Icon keys the app knows how to draw (the 6 default jars + extras for new jars). */
export const JAR_ICONS = [
  'essentials',
  'emergency',
  'travel',
  'shopping',
  'education',
  'invest',
  'home',
  'health',
  'gift',
  'car',
  'pet',
  'other',
] as const;

const nameSchema = z.string().trim().min(1).max(30);
const iconSchema = z.enum(JAR_ICONS);
const colorSchema = z.string().regex(/^#[0-9A-Fa-f]{6}$/, 'Color must be #RRGGBB');

export const createJarSchema = z.strictObject({
  name: nameSchema,
  icon: iconSchema,
  color: colorSchema,
  isSavings: z.boolean().default(false),
});
export type CreateJarInput = z.infer<typeof createJarSchema>;

export const updateJarSchema = z
  .strictObject({
    name: nameSchema.optional(),
    icon: iconSchema.optional(),
    color: colorSchema.optional(),
    isSavings: z.boolean().optional(),
  })
  .refine((v) => Object.values(v).some((x) => x !== undefined), {
    message: 'At least one field (name, icon, color, isSavings) is required',
  });
export type UpdateJarInput = z.infer<typeof updateJarSchema>;

export interface Jar {
  id: string;
  name: string;
  icon: string;
  color: string;
  balance: number;
  isSavings: boolean;
  order: number;
  createdAt: string | null;
}

export function toJar(id: string, data: DocumentData): Jar {
  return {
    id,
    name: String(data.name ?? ''),
    icon: String(data.icon ?? 'other'),
    color: String(data.color ?? '#9E9E9E'),
    balance: Number(data.balance ?? 0),
    isSavings: Boolean(data.isSavings),
    order: Number(data.order ?? 0),
    createdAt: toIso(data.createdAt),
  };
}

const sameName = (a: unknown, b: string) =>
  String(a ?? '').trim().toLocaleLowerCase('vi') === b.trim().toLocaleLowerCase('vi');

const userNotFound = () => new NotFoundError('user_not_found', 'User profile not found');
const jarNotFound = () => new NotFoundError('jar_not_found', 'Jar not found');
const nameTaken = () => new ConflictError('jar_name_taken', 'A jar with this name already exists');

export async function listJars(uid: string): Promise<Jar[]> {
  const [userSnap, jarsSnap] = await Promise.all([
    userDoc(uid).get(),
    jarsCol(uid).orderBy('order').get(),
  ]);
  if (!userSnap.exists) throw userNotFound();
  return jarsSnap.docs.map((d) => toJar(d.id, d.data()));
}

export async function createJar(uid: string, input: CreateJarInput, now: Date): Promise<Jar> {
  return db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userDoc(uid));
    if (!userSnap.exists) throw userNotFound();
    const existing = await tx.get(jarsCol(uid));
    if (existing.docs.some((d) => sameName(d.get('name'), input.name))) throw nameTaken();

    const order = existing.docs.reduce((max, d) => Math.max(max, Number(d.get('order') ?? 0)), -1) + 1;
    const ref = jarsCol(uid).doc();
    const data = {
      name: input.name,
      icon: input.icon,
      color: input.color.toUpperCase(),
      balance: 0,
      isSavings: input.isSavings,
      order,
      createdAt: Timestamp.fromDate(now),
    };
    tx.create(ref, data);
    return toJar(ref.id, data);
  });
}

export async function updateJar(uid: string, jarId: string, input: UpdateJarInput): Promise<Jar> {
  const ref = jarsCol(uid).doc(jarId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw jarNotFound();
    if (input.name !== undefined) {
      const others = await tx.get(jarsCol(uid));
      if (others.docs.some((d) => d.id !== jarId && sameName(d.get('name'), input.name ?? ''))) {
        throw nameTaken();
      }
    }
    // Turning a jar into / out of savings changes whether it has a spending limit (reads before writes).
    const syncLimit =
      input.isSavings !== undefined && input.isSavings !== Boolean(snap.get('isSavings'))
        ? await prepareSavingsToggle(tx, uid, jarId, input.isSavings)
        : undefined;
    const changes: Record<string, unknown> = {};
    if (input.name !== undefined) changes.name = input.name;
    if (input.icon !== undefined) changes.icon = input.icon;
    if (input.color !== undefined) changes.color = input.color.toUpperCase();
    if (input.isSavings !== undefined) changes.isSavings = input.isSavings;
    tx.update(ref, changes);
    syncLimit?.();
    return toJar(jarId, { ...snap.data(), ...changes });
  });
}

/** Deletes an empty jar; a jar that still holds money → 409 `jar_not_empty`. */
export async function deleteJar(uid: string, jarId: string): Promise<void> {
  const ref = jarsCol(uid).doc(jarId);
  const budgetRef = budgetsCol(uid).doc(jarId);
  await db.runTransaction(async (tx) => {
    const [snap, budgetSnap, planSnap] = await tx.getAll(ref, budgetRef, planDoc(uid));
    if (!snap?.exists) throw jarNotFound();
    if (Number(snap.get('balance') ?? 0) !== 0) {
      throw new ConflictError('jar_not_empty', 'Move the money out of this jar before deleting it');
    }
    tx.delete(ref);
    if (budgetSnap?.exists) tx.delete(budgetRef); // the jar's spending limit goes with it
    removeJarFromPlan(tx, uid, planSnap, jarId); // and its share of the monthly plan
  });
}
