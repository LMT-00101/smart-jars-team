import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { expenseSchema, recordExpense } from '../services/expense_service';

export function createExpensesRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/expenses', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(expenseSchema, req.body);
    res.status(201).json(await recordExpense(uid, input, deps.clock()));
  });

  return router;
}
