import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { docIdSchema } from '../services/ledger';
import { refundRequestSchema, requestRefund } from '../services/refund_service';
import {
  getTransaction,
  listTransactions,
  monthSchema,
  searchQuerySchema,
  searchTransactions,
} from '../services/transaction_query_service';

export function createTransactionsRouter(deps: AppDeps): Router {
  const router = Router();

  router.get('/transactions', async (req, res) => {
    const { uid } = currentUser(req);
    const month = parse(monthSchema, req.query.month);
    res.json(await listTransactions(uid, month, deps.clock()));
  });

  // Registered before /transactions/:id so that "search" is not taken as an id.
  router.get('/transactions/search', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(searchQuerySchema, { q: req.query.q ?? '', limit: req.query.limit });
    res.json(await searchTransactions(uid, input));
  });

  router.get('/transactions/:id', async (req, res) => {
    const { uid } = currentUser(req);
    const id = parse(docIdSchema, req.params.id);
    res.json(await getTransaction(uid, id));
  });

  router.post('/transactions/:id/refund-request', async (req, res) => {
    const { uid } = currentUser(req);
    const id = parse(docIdSchema, req.params.id);
    const input = parse(refundRequestSchema, req.body ?? {});
    res.json(await requestRefund(uid, id, input, deps.clock()));
  });

  return router;
}
