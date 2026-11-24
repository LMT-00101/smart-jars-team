import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import { docIdSchema } from '../services/ledger';
import {
  createReceipt,
  createReceiptSchema,
  getReceipt,
  listReceipts,
  listReceiptsQuerySchema,
  scanReceipt,
  scanSchema,
} from '../services/receipt_service';

/**
 * POST /receipts/scan (read a photo, writes nothing), POST /receipts (save = expense + receipt),
 * GET /receipts?month=&category=, GET /receipts/{id}.
 * The scan body may be up to 6 MB: its JSON parser is mounted in app.ts before the global 2 MB one.
 */
export function createReceiptsRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/receipts/scan', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(scanSchema, req.body);
    res.json(await scanReceipt(uid, input, deps.receiptOcr, deps.clock()));
  });

  router.post('/receipts', async (req, res) => {
    const { uid } = currentUser(req);
    const input = parse(createReceiptSchema, req.body);
    res.status(201).json(await createReceipt(uid, input, deps.clock()));
  });

  router.get('/receipts', async (req, res) => {
    const { uid } = currentUser(req);
    const query = parse(listReceiptsQuerySchema, { month: req.query.month, category: req.query.category });
    res.json(await listReceipts(uid, query, deps.clock()));
  });

  router.get('/receipts/:id', async (req, res) => {
    const { uid } = currentUser(req);
    const id = parse(docIdSchema, req.params.id);
    res.json(await getReceipt(uid, id));
  });

  return router;
}
