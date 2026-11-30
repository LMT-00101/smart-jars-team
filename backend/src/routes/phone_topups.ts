import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { phoneTopup, phoneTopupSchema } from '../services/phone_topup_service';

/** POST /phone-topups: 201 with the transaction, whose status may be `failed` (carrier refused). */
export function createPhoneTopupsRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/phone-topups', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(phoneTopupSchema, req.body);
    res.status(201).json(await phoneTopup(uid, input, deps.phoneTopupGateway, deps.clock));
  });

  return router;
}
