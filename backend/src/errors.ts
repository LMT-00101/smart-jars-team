/** Error carrying an HTTP status and a stable English error code for the API response. */
export class AppError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'AppError';
  }
}

export class BadRequestError extends AppError {
  constructor(code: string, message: string) {
    super(400, code, message);
  }
}

export class UnauthorizedError extends AppError {
  constructor(code = 'unauthorized', message = 'Missing or invalid ID token') {
    super(401, code, message);
  }
}

export class ForbiddenError extends AppError {
  constructor(code: string, message: string) {
    super(403, code, message);
  }
}

export class TooManyRequestsError extends AppError {
  constructor(
    code: string,
    message: string,
    /** Sent as the `Retry-After` header when set. */
    public readonly retryAfterSeconds?: number,
  ) {
    super(429, code, message);
  }
}

export class NotFoundError extends AppError {
  constructor(code = 'not_found', message = 'Resource not found') {
    super(404, code, message);
  }
}

export class ConflictError extends AppError {
  constructor(code: string, message: string) {
    super(409, code, message);
  }
}

export class ValidationError extends AppError {
  constructor(message: string) {
    super(422, 'validation_error', message);
  }
}

export class InsufficientBalanceError extends BadRequestError {
  constructor(message = 'Insufficient balance') {
    super('insufficient_balance', message);
  }
}
