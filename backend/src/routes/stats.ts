import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { monthlyQuerySchema, monthlyStats, spendByJar } from '../services/stats_service';
import { monthSchema } from '../services/transaction_query_service';

export function createStatsRouter(deps: AppDeps): Router {
  const router = Router();

  router.get('/stats/monthly', async (req, res) => {
    const { uid } = currentUser(req);
    const query = parse(monthlyQuerySchema, req.query);
    res.json(await monthlyStats(uid, query, deps.clock()));
  });

  router.get('/stats/by-jar', async (req, res) => {
    const { uid } = currentUser(req);
    const month = parse(monthSchema, req.query.month);
    res.json(await spendByJar(uid, month, deps.clock()));
  });

  return router;
}
