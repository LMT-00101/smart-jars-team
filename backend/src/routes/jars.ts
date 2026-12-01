import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import {
  createJar,
  createJarSchema,
  deleteJar,
  listJars,
  updateJar,
  updateJarSchema,
} from '../services/jar_service';
import { jarTransferSchema, transferBetweenJars } from '../services/jar_transfer_service';
import { docIdSchema } from '../services/ledger';
import { sweepJars, sweepSchema } from '../services/sweep_service';

export function createJarsRouter(deps: AppDeps): Router {
  const router = Router();

  router.get('/jars', async (req, res) => {
    res.json(await listJars(currentUser(req).uid));
  });

  router.post('/jars', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(createJarSchema, req.body);
    res.status(201).json(await createJar(uid, input, deps.clock()));
  });

  router.post('/jars/transfers', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(jarTransferSchema, req.body);
    res.status(201).json(await transferBetweenJars(uid, input, deps.clock()));
  });

  router.post('/jars/sweep', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(sweepSchema, req.body);
    res.status(201).json(await sweepJars(uid, input, deps.clock()));
  });

  router.patch('/jars/:id', async (req, res) => {
    const { uid } = currentUser(req);
    const jarId = parse(docIdSchema, req.params.id);
    const input = parse(updateJarSchema, req.body);
    res.json(await updateJar(uid, jarId, input));
  });

  router.delete('/jars/:id', async (req, res) => {
    const { uid } = currentUser(req);
    const jarId = parse(docIdSchema, req.params.id);
    await deleteJar(uid, jarId);
    res.status(204).end();
  });

  return router;
}
