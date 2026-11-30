import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { fakeClock, instantBank, registerUser, resetEmulators, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('notifications', () => {
  let app: ReturnType<typeof createApp>;
  let clock: ReturnType<typeof fakeClock>;
  let a: { idToken: string; uid: string };
  let b: { idToken: string; uid: string };

  const list = (token: string, query = '') => request(app).get(`/api/v1/notifications${query}`).set(auth(token));
  /** A wallet → B transfer: one notification for A, one for B. */
  const transfer = async (amount: number) => {
    await request(app)
      .post('/api/v1/transfers')
      .set(auth(a.idToken))
      .send({ from: { kind: 'wallet' }, to: { kind: 'user', accountNo: '0987654321' }, amount })
      .expect(201);
    clock.advance(1000);
  };

  beforeEach(async () => {
    await resetEmulators();
    clock = fakeClock(new Date('2026-11-21T03:00:00Z'));
    app = createApp({ clock, bankGateway: instantBank() });
    a = await registerUser(app, '0912345678', 'Nguyễn Văn A');
    b = await registerUser(app, '0987654321', 'Trần Thị B');
    await setBalances(a.uid, { wallet: 1_000_000 });
  });

  it('GET lists newest first with the unread count', async () => {
    await transfer(10_000);
    await transfer(20_000);
    await transfer(30_000);

    const res = await list(b.idToken);
    expect(res.status).toBe(200);
    expect(res.body.unreadCount).toBe(3);
    expect(res.body.items.map((n: { body: string }) => n.body)).toEqual([
      'Bạn nhận 30.000 đ từ Nguyễn Văn A (0912345678).',
      'Bạn nhận 20.000 đ từ Nguyễn Văn A (0912345678).',
      'Bạn nhận 10.000 đ từ Nguyễn Văn A (0912345678).',
    ]);
    expect(res.body.items[0]).toMatchObject({ title: 'Nhận tiền', read: false, createdAt: '2026-11-21T03:00:02.000Z' });
    expect(typeof res.body.items[0].txId).toBe('string');
  });

  it('limit returns fewer items but the full unread count', async () => {
    await transfer(10_000);
    await transfer(20_000);
    const res = await list(b.idToken, '?limit=1');
    expect(res.body.items).toHaveLength(1);
    expect(res.body.unreadCount).toBe(2);
  });

  it.each(['?limit=0', '?limit=101', '?limit=abc'])('422 for %s', async (q) => {
    const res = await list(b.idToken, q);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it('a user only sees their own notifications', async () => {
    await transfer(10_000);
    const mine = await list(a.idToken);
    const theirs = await list(b.idToken);
    expect(mine.body.items.map((n: { title: string }) => n.title)).toEqual(['Chuyển tiền thành công']);
    expect(theirs.body.items.map((n: { title: string }) => n.title)).toEqual(['Nhận tiền']);
    const ids = new Set(mine.body.items.map((n: { id: string }) => n.id));
    expect(theirs.body.items.some((n: { id: string }) => ids.has(n.id))).toBe(false);
  });

  it('POST read-all marks every unread notification read, only for the caller', async () => {
    await transfer(10_000);
    await transfer(20_000);

    const res = await request(app).post('/api/v1/notifications/read-all').set(auth(b.idToken));
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ updated: 2 });
    const after = await list(b.idToken);
    expect(after.body.unreadCount).toBe(0);
    expect(after.body.items.every((n: { read: boolean }) => n.read)).toBe(true);
    expect((await list(a.idToken)).body.unreadCount).toBe(2);

    const again = await request(app).post('/api/v1/notifications/read-all').set(auth(b.idToken));
    expect(again.body).toEqual({ updated: 0 });
  });

  it('POST /notifications/{id}/read marks one notification read', async () => {
    await transfer(10_000);
    await transfer(20_000);
    const [newest] = (await list(b.idToken)).body.items as { id: string }[];

    const res = await request(app).post(`/api/v1/notifications/${newest!.id}/read`).set(auth(b.idToken));
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: newest!.id, read: true, title: 'Nhận tiền' });
    const after = await list(b.idToken);
    expect(after.body.unreadCount).toBe(1);
    expect(after.body.items[0].read).toBe(true);
    expect(after.body.items[1].read).toBe(false);
  });

  it("POST /notifications/{id}/read → 404 for someone else's notification", async () => {
    await transfer(10_000);
    const [hers] = (await list(b.idToken)).body.items as { id: string }[];

    const res = await request(app).post(`/api/v1/notifications/${hers!.id}/read`).set(auth(a.idToken));
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('notification_not_found');
    expect((await list(b.idToken)).body.unreadCount).toBe(1);

    const unknown = await request(app).post('/api/v1/notifications/nope/read').set(auth(b.idToken));
    expect(unknown.status).toBe(404);
  });

  it('401 without a token', async () => {
    expect((await request(app).get('/api/v1/notifications')).status).toBe(401);
    expect((await request(app).post('/api/v1/notifications/read-all')).status).toBe(401);
  });
});
