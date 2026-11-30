import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { docIdSchema } from '../services/ledger';
import {
  createLinkedBank,
  createLinkedBankSchema,
  deleteLinkedBank,
  listLinkedBanks,
} from '../services/linked_bank_service';

export function createLinkedBanksRouter(deps: AppDeps): Router {
  const router = Router();

  router.get('/linked-banks', async (req, res) => {
    res.json(await listLinkedBanks(currentUser(req).uid));
  });

  router.post('/linked-banks', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(createLinkedBankSchema, req.body);
    res.status(201).json(await createLinkedBank(uid, input, deps.clock()));
  });

  router.delete('/linked-banks/:id', async (req, res) => {
    const { uid } = currentUser(req);
    const id = parse(docIdSchema, req.params.id);
    await deleteLinkedBank(uid, id);
    res.status(204).end();
  });

  return router;
}
