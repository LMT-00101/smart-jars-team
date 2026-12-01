import express, { Router, type Express } from 'express';
import swaggerUi from 'swagger-ui-express';
import { defaultDeps, type AppDeps } from './deps';
import { openApiDocument } from './docs/openapi';
import { requireAuth } from './middleware/auth';
import { errorHandler, notFoundHandler } from './middleware/error';
import { accountsRouter } from './routes/accounts';
import { createAuthRouter } from './routes/auth';
import { createBankTransfersRouter } from './routes/bank_transfers';
import { createExpensesRouter } from './routes/expenses';
import { createJarsRouter } from './routes/jars';
import { createLinkedBanksRouter } from './routes/linked_banks';
import { createNotificationsRouter } from './routes/notifications';
import { createPhoneTopupsRouter } from './routes/phone_topups';
import { createPlanRouter } from './routes/plan';
import { createReceiptsRouter } from './routes/receipts';
import { createStatsRouter } from './routes/stats';
import { createTransactionsRouter } from './routes/transactions';
import { createTransfersRouter } from './routes/transfers';
import { createUsersRouter } from './routes/users';

export function createApp(overrides: Partial<AppDeps> = {}): Express {
  const deps = defaultDeps(overrides);
  const app = express();
  app.disable('x-powered-by');
  // Receipt photos are bigger than other bodies: their parser runs first (body-parser skips an already
  // parsed body), everything else keeps the 2 MB limit.
  app.use('/api/v1/receipts/scan', express.json({ limit: '6mb' }));
  app.use(express.json({ limit: '2mb' }));

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', time: new Date().toISOString() });
  });
  app.get('/docs.json', (_req, res) => {
    res.json(openApiDocument);
  });
  app.use('/docs', swaggerUi.serve, swaggerUi.setup(openApiDocument));

  const api = Router();
  // Public: sign-up OTP. Everything registered after requireAuth needs an ID token.
  api.use(createAuthRouter(deps));
  api.use(requireAuth);
  api.use(createUsersRouter(deps));
  api.use(accountsRouter);
  api.use(createJarsRouter(deps));
  api.use(createPlanRouter(deps));
  api.use(createExpensesRouter(deps));
  api.use(createLinkedBanksRouter(deps));
  api.use(createBankTransfersRouter(deps));
  api.use(createTransactionsRouter(deps));
  api.use(createStatsRouter(deps));
  api.use(createTransfersRouter(deps));
  api.use(createNotificationsRouter());
  api.use(createReceiptsRouter(deps));
  api.use(createPhoneTopupsRouter(deps));
  app.use('/api/v1', api);

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
