/**
 * Notifications of the signed-in user (`users/{uid}/notifications`). They are written together with
 * each transaction (see `ledger.ts`); the app polls the list and marks them read.
 */
import type { DocumentData } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../config/firebase';
import { NotFoundError } from '../errors';
import { notificationsCol, userDoc } from './ledger';
import { toIso } from './timestamps';

export const DEFAULT_NOTIFICATION_LIMIT = 50;
export const MAX_NOTIFICATION_LIMIT = 100;
/** Firestore allows at most 500 writes per batch. */
const BATCH_SIZE = 500;

/** `?limit=` query value (string) → integer 1–100, default 50. */
export const notificationLimitSchema = z.coerce
  .number()
  .int()
  .min(1)
  .max(MAX_NOTIFICATION_LIMIT)
  .default(DEFAULT_NOTIFICATION_LIMIT);

export interface NotificationDto {
  id: string;
  title: string;
  body: string;
  read: boolean;
  createdAt: string | null;
  txId: string | null;
  /** `transaction` (default, also for older documents), `budgetWarning` or `budgetExceeded`. */
  type: string;
}

export interface NotificationList {
  unreadCount: number;
  items: NotificationDto[];
}

export function toNotification(id: string, data: DocumentData): NotificationDto {
  return {
    id,
    title: String(data.title ?? ''),
    body: String(data.body ?? ''),
    read: Boolean(data.read),
    createdAt: toIso(data.createdAt),
    txId: (data.txId as string | null | undefined) ?? null,
    type: (data.type as string | undefined) ?? 'transaction',
  };
}

const userNotFound = () => new NotFoundError('user_not_found', 'User profile not found');
const notificationNotFound = () => new NotFoundError('notification_not_found', 'Notification not found');

async function requireUser(uid: string): Promise<void> {
  if (!(await userDoc(uid).get()).exists) throw userNotFound();
}

/** Newest first, plus the number of unread notifications (all of them, not only the returned page). */
export async function listNotifications(uid: string, limit: number): Promise<NotificationList> {
  await requireUser(uid);
  const col = notificationsCol(uid);
  const [page, unread] = await Promise.all([
    col.orderBy('createdAt', 'desc').limit(limit).get(),
    col.where('read', '==', false).count().get(),
  ]);
  return {
    unreadCount: unread.data().count,
    items: page.docs.map((d) => toNotification(d.id, d.data())),
  };
}

/** Marks every unread notification as read; returns how many changed. */
export async function markAllRead(uid: string): Promise<{ updated: number }> {
  await requireUser(uid);
  const unread = await notificationsCol(uid).where('read', '==', false).get();
  for (let i = 0; i < unread.docs.length; i += BATCH_SIZE) {
    const batch = db.batch();
    for (const doc of unread.docs.slice(i, i + BATCH_SIZE)) batch.update(doc.ref, { read: true });
    await batch.commit();
  }
  return { updated: unread.size };
}

/** Marks one notification of the user as read (404 when it is not theirs). */
export async function markRead(uid: string, id: string): Promise<NotificationDto> {
  const ref = notificationsCol(uid).doc(id);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw notificationNotFound();
    if (!snap.get('read')) tx.update(ref, { read: true });
    return toNotification(snap.id, { ...snap.data(), read: true });
  });
}
