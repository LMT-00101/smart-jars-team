import type { z } from 'zod';
import { ValidationError } from '../errors';

/** Parses `value` with `schema`, throwing a 422 `validation_error` describing the first issue. */
export function parse<T extends z.ZodType>(schema: T, value: unknown): z.infer<T> {
  const result = schema.safeParse(value);
  if (!result.success) {
    const issue = result.error.issues[0];
    const path = issue && issue.path.length > 0 ? `${issue.path.join('.')}: ` : '';
    throw new ValidationError(`${path}${issue?.message ?? 'Invalid input'}`);
  }
  return result.data;
}
