import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createApp } from '../src/app';

const app = createApp();

describe('system endpoints', () => {
  it('GET /health returns ok without a token', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('ok');
    expect(typeof res.body.time).toBe('string');
  });

  it('GET /docs.json documents every Phase 1 endpoint', async () => {
    const res = await request(app).get('/docs.json');
    expect(res.status).toBe(200);
    expect(Object.keys(res.body.paths)).toEqual(
      expect.arrayContaining([
        '/health',
        '/api/v1/auth/otp/request',
        '/api/v1/auth/otp/verify',
        '/api/v1/users',
        '/api/v1/users/me',
        '/api/v1/accounts/{accountNo}',
      ]),
    );
  });

  it('GET /docs.json documents the Phase 3 endpoints', async () => {
    const res = await request(app).get('/docs.json');
    expect(Object.keys(res.body.paths)).toEqual(
      expect.arrayContaining([
        '/api/v1/linked-banks',
        '/api/v1/linked-banks/{id}',
        '/api/v1/topups',
        '/api/v1/withdrawals',
        '/api/v1/transactions',
        '/api/v1/transactions/{id}',
      ]),
    );
    expect(res.body.components.schemas.Transaction.properties).toHaveProperty('failureReason');
  });

  it('GET /docs serves Swagger UI', async () => {
    const res = await request(app).get('/docs/').redirects(1);
    expect(res.status).toBe(200);
    expect(res.text).toContain('swagger-ui');
  });

  it('unknown route returns JSON 404', async () => {
    const res = await request(app).get('/nope');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('not_found');
  });
});

describe('auth middleware', () => {
  it('rejects requests without a token', async () => {
    const res = await request(app).get('/api/v1/users/me');
    expect(res.status).toBe(401);
    expect(res.body).toEqual({ error: 'unauthorized', message: expect.any(String) });
  });

  it('rejects a malformed token', async () => {
    const res = await request(app).get('/api/v1/users/me').set('Authorization', 'Bearer not-a-token');
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('invalid_token');
  });

  it('OTP endpoints are public (no 401 without a token)', async () => {
    const res = await request(app).post('/api/v1/auth/otp/verify').send({});
    expect(res.status).toBe(422);
  });

  it('rejects a non-Bearer scheme', async () => {
    const res = await request(app).get('/api/v1/users/me').set('Authorization', 'Basic abc');
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('unauthorized');
  });
});
