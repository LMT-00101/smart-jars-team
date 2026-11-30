import { Router } from 'express';
import { parse } from '../middleware/validate';
import { phoneSchema } from '../services/schemas';
import { findAccount } from '../services/user_service';

export const accountsRouter = Router();

accountsRouter.get('/accounts/:accountNo', async (req, res) => {
  const accountNo = parse(phoneSchema, req.params.accountNo);
  res.json(await findAccount(accountNo));
});
