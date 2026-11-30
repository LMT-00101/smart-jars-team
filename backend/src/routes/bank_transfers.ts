import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { topup, topupSchema, withdraw, withdrawalSchema } from '../services/bank_transfer_service';

/** POST /topups and POST /withdrawals. Both answer 201 with the transaction, whose status may be `failed`. */
export function createBankTransfersRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/topups', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(topupSchema, req.body);
    res.status(201).json(await topup(uid, input, deps.bankGateway, deps.clock));
  });

  router.post('/withdrawals', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(withdrawalSchema, req.body);
    res.status(201).json(await withdraw(uid, input, deps.bankGateway, deps.clock));
  });

  return router;
}
