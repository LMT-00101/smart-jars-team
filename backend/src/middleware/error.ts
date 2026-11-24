import type { NextFunction, Request, Response } from 'express';
import { AppError, TooManyRequestsError } from '../errors';

interface BodyParserError {
  type?: string;
  status?: number;
}

export function notFoundHandler(req: Request, res: Response): void {
  res.status(404).json({ error: 'not_found', message: `No route for ${req.method} ${req.path}` });
}

export function errorHandler(err: unknown, _req: Request, res: Response, _next: NextFunction): void {
  if (err instanceof AppError) {
    if (err instanceof TooManyRequestsError && err.retryAfterSeconds !== undefined) {
      res.set('Retry-After', String(err.retryAfterSeconds));
    }
    res.status(err.status).json({ error: err.code, message: err.message });
    return;
  }
  const parserError = err as BodyParserError;
  if (parserError.type === 'entity.parse.failed') {
    res.status(422).json({ error: 'invalid_json', message: 'Request body is not valid JSON' });
    return;
  }
  if (parserError.type === 'entity.too.large') {
    res.status(413).json({ error: 'payload_too_large', message: 'Request body is too large' });
    return;
  }
  console.error(err);
  res.status(500).json({ error: 'internal_error', message: 'Internal server error' });
}
