import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { MAX_LINKED_BANKS } from '../src/services/linked_bank_service';
import { fakeClock, registerUser, resetEmulators } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });
const VCB = {
  bankBin: '970436',
  bankShortName: 'Vietcombank',
  logo: 'https://cdn.example.com/vcb.png',
  accountNumber: '0011223344556',
  holderName: '  Nguyễn Văn A ',
};

describe('/api/v1/linked-banks', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;

  const link = (body: object, t = token) => request(app).post('/api/v1/linked-banks').set(auth(t)).send(body);

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
  });

  it('links a bank: stores only the masked number, holder in upper case', async () => {
    const res = await link(VCB);
    expect(res.status).toBe(201);
    expect(res.body).toEqual({
      id: expect.stringMatching(/^[0-9a-f]{20}$/),
      bankBin: '970436',
      bankShortName: 'Vietcombank',
      logo: 'https://cdn.example.com/vcb.png',
      accountMasked: '****4556',
      holderName: 'NGUYỄN VĂN A',
      createdAt: '2026-11-21T03:00:00.000Z',
    });
    const doc = await db.doc(`users/${uid}/linkedBanks/${res.body.id}`).get();
    expect(JSON.stringify(doc.data())).not.toContain('0011223344556');

    const list = await request(app).get('/api/v1/linked-banks').set(auth(token)).expect(200);
    expect(list.body).toEqual([res.body]);
  });

  it('logo is optional (null)', async () => {
    const noLogo: Partial<typeof VCB> = { ...VCB };
    delete noLogo.logo;
    const res = await link(noLogo).expect(201);
    expect(res.body.logo).toBeNull();
  });

  it('409 bank_already_linked when the same account is linked twice', async () => {
    await link(VCB).expect(201);
    const res = await link({ ...VCB, holderName: 'Khác' });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('bank_already_linked');
    // Same number at another bank is a different account.
    await link({ ...VCB, bankBin: '970415', bankShortName: 'VietinBank' }).expect(201);
    expect((await request(app).get('/api/v1/linked-banks').set(auth(token))).body).toHaveLength(2);
  });

  it(`409 linked_bank_limit after ${MAX_LINKED_BANKS} banks`, async () => {
    for (let i = 0; i < MAX_LINKED_BANKS; i++) {
      await link({ ...VCB, accountNumber: `10000000${i}` }).expect(201);
    }
    const res = await link({ ...VCB, accountNumber: '999999999' });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('linked_bank_limit');
  });

  it.each([
    [{ ...VCB, bankBin: '97043' }],
    [{ ...VCB, accountNumber: '12345' }],
    [{ ...VCB, accountNumber: '12345abc' }],
    [{ ...VCB, holderName: '   ' }],
    [{ ...VCB, logo: 'http://insecure.example.com/a.png' }],
    [{ ...VCB, extra: 1 }],
  ])('422 for invalid input %#', async (body) => {
    const res = await link(body);
    expect(res.status).toBe(422);
    expect(res.body.error).toBe('validation_error');
  });

  it('deletes a linked bank', async () => {
    const { body } = await link(VCB).expect(201);
    await request(app).delete(`/api/v1/linked-banks/${body.id}`).set(auth(token)).expect(204);
    expect((await request(app).get('/api/v1/linked-banks').set(auth(token))).body).toEqual([]);
    // Can be linked again afterwards.
    await link(VCB).expect(201);
  });

  it('404 linked_bank_not_found when deleting a bank that does not exist', async () => {
    const res = await request(app).delete('/api/v1/linked-banks/doesNotExist123').set(auth(token));
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('linked_bank_not_found');
  });

  it('another user neither sees nor deletes my banks', async () => {
    const { body } = await link(VCB).expect(201);
    const other = await registerUser(app, '0987654321');
    const list = await request(app).get('/api/v1/linked-banks').set(auth(other.idToken)).expect(200);
    expect(list.body).toEqual([]);
    const del = await request(app).delete(`/api/v1/linked-banks/${body.id}`).set(auth(other.idToken));
    expect(del.status).toBe(404);
    // The other user may link the same account for themselves.
    await link(VCB, other.idToken).expect(201);
    expect((await request(app).get('/api/v1/linked-banks').set(auth(token))).body).toHaveLength(1);
  });

  it('401 without a token', async () => {
    await request(app).get('/api/v1/linked-banks').expect(401);
  });
});
