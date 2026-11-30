import { Router } from 'express';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { docIdSchema } from '../services/ledger';
import {
  listNotifications,
  markAllRead,
  markRead,
  notificationLimitSchema,
} from '../services/notification_service';

export function createNotificationsRouter(): Router {
  const router = Router();

  router.get('/notifications', async (req, res) => {
    const { uid } = currentUser(req);
    const limit = parse(notificationLimitSchema, req.query.limit);
    res.json(await listNotifications(uid, limit));
  });

  router.post('/notifications/read-all', async (req, res) => {
    res.json(await markAllRead(currentUser(req).uid));
  });

  router.post('/notifications/:id/read', async (req, res) => {
    const { uid } = currentUser(req);
    const id = parse(docIdSchema, req.params.id);
    res.json(await markRead(uid, id));
  });

  return router;
}
