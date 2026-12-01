import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { distribute, distributeSchema, getPlan, planProgress, savePlan, savePlanSchema } from '../services/plan_service';
import { monthSchema } from '../services/transaction_query_service';

export function createPlanRouter(deps: AppDeps): Router {
  const router = Router();

  router.get('/plan', async (req, res) => {
    res.json(await getPlan(currentUser(req).uid));
  });

  router.put('/plan', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(savePlanSchema, req.body);
    res.json(await savePlan(uid, input, deps.clock()));
  });

  // Registered before any `/plan/:id` style route would be.
  router.get('/plan/progress', async (req, res) => {
    const { uid } = currentUser(req);
    const month = parse(monthSchema, req.query.month);
    res.json(await planProgress(uid, month, deps.clock()));
  });

  router.post('/plan/distribute', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(distributeSchema, req.body);
    res.status(201).json(await distribute(uid, input, deps.clock()));
  });

  return router;
}
