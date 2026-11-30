import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { transfer, transferSchema } from '../services/transfer_service';

/** POST /transfers: to another Smart Jars user or to a bank account. 201 with the sender's transaction. */
export function createTransfersRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/transfers', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(transferSchema, req.body);
    res.status(201).json(await transfer(uid, input, deps.bankGateway, deps.clock));
  });

  return router;
}
