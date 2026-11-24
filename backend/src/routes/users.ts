import { Router } from 'express';
import type { AppDeps } from '../deps';
import { currentUser } from '../middleware/auth';
import { parse } from '../middleware/validate';
import {
  createUser,
  createUserSchema,
  getUser,
  updateUser,
  updateUserSchema,
} from '../services/user_service';

export function createUsersRouter(deps: AppDeps): Router {
  const router = Router();

  router.post('/users', async (req, res) => {
    const user = currentUser(req);
    const input = parse(createUserSchema, req.body);
    const { profile, created } = await createUser(user.uid, user.email, input, deps.clock());
    res.status(created ? 201 : 200).json(profile);
  });

  router.get('/users/me', async (req, res) => {
    const user = currentUser(req);
    res.json(await getUser(user.uid));
  });

  router.patch('/users/me', async (req, res) => {
    const user = currentUser(req);
    const input = parse(updateUserSchema, req.body);
    res.json(await updateUser(user.uid, input));
  });

  return router;
}
