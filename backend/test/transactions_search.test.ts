import { Timestamp } from 'firebase-admin/firestore';
import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { amountDigits, normalizeSearch } from '../src/services/search_text';
import { fakeClock, registerUser, resetEmulators } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

/** Writes a transaction straight into the emulator (test setup only). */
async function addTx(uid: string, createdAt: string, fields: Record<string, unknown>): Promise<string> {
  const ref = db.collection(`users/${uid}/transactions`).doc();
  await ref.set({
    code: 'SJ261121AAAAAA',
    type: 'expense',
    title: 'Giao dịch thử',
    amount: 1000,
    direction: 'out',
    status: 'success',
    source: { kind: 'wallet', id: null, label: 'Ví' },
    target: { kind: 'merchant', id: null, label: 'Khác' },
    category: null,
    note: null,
    receiptId: null,
    failureReason: null,
    ...fields,
    createdAt: Timestamp.fromDate(new Date(createdAt)),
  });
  return ref.id;
}

describe('normalizeSearch / amountDigits', () => {
  it('removes case, Vietnamese diacritics and extra spaces', () => {
    expect(normalizeSearch('  Chuyển   TIỀN đến Đà Nẵng ')).toBe('chuyen tien den da nang');
    expect(normalizeSearch('Nhận tiền từ Trần Thị B')).toBe('nhan tien tu tran thi b');
  });

  it('reads amount queries', () => {
    expect(amountDigits('200.000')).toBe('200000');
    expect(amountDigits('1,250,000 đ')).toBe('1250000');
    expect(amountDigits('50000')).toBe('50000');
    expect(amountDigits('chuyen')).toBeNull();
    expect(amountDigits('SJ261121')).toBeNull();
  });
});

describe('GET /api/v1/transactions/search', () => {
  let app: ReturnType<typeof createApp>;
  let token: string;
  let uid: string;

  const search = (query: string, t = token) => request(app).get(`/api/v1/transactions/search${query}`).set(auth(t));
  const q = (text: string, extra = '') => search(`?q=${encodeURIComponent(text)}${extra}`);
  const ids = (res: request.Response) => (res.body.items as { id: string }[]).map((i) => i.id);

  beforeEach(async () => {
    await resetEmulators();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')) });
    ({ idToken: token, uid } = await registerUser(app, '0912345678'));
  });

  it('matches titles ignoring case and diacritics, newest first, across months', async () => {
    const old = await addTx(uid, '2025-01-10T03:00:00Z', { title: 'Chuyển tiền đến Trần Thị B', type: 'p2pOut' });
    const recent = await addTx(uid, '2026-11-20T03:00:00Z', { title: 'Chuyển tiền đến Lê Văn C', type: 'p2pOut' });
    await addTx(uid, '2026-11-19T03:00:00Z', { title: 'Chi tiêu Ăn uống' });

    const res = await q('chuyen TIEN');
    expect(res.status).toBe(200);
    expect(res.body.query).toBe('chuyen TIEN');
    expect(ids(res)).toEqual([recent, old]);
    expect(res.body.items[0]).toMatchObject({ title: 'Chuyển tiền đến Lê Văn C', type: 'p2pOut' });
  });

  it('matches the code, the note and the counterparty labels', async () => {
    const byCode = await addTx(uid, '2026-11-01T03:00:00Z', { code: 'SJ261101XYZ789' });
    const byNote = await addTx(uid, '2026-11-02T03:00:00Z', { note: 'Trả tiền ăn trưa' });
    const bySource = await addTx(uid, '2026-11-03T03:00:00Z', {
      type: 'p2pIn',
      source: { kind: 'user', id: '0987654321', label: 'Trần Thị Bình' },
    });

    expect(ids(await q('xyz789'))).toEqual([byCode]);
    expect(ids(await q('an trua'))).toEqual([byNote]);
    expect(ids(await q('binh'))).toEqual([bySource]);
  });

  it('matches amounts written with separators', async () => {
    const a = await addTx(uid, '2026-11-01T03:00:00Z', { amount: 200_000 });
    const b = await addTx(uid, '2026-11-02T03:00:00Z', { amount: 1_200_000 });
    await addTx(uid, '2026-11-03T03:00:00Z', { amount: 150_000 });

    expect(ids(await q('200.000'))).toEqual([b, a]);
    expect(ids(await q('1.200.000 đ'))).toEqual([b]);
  });

  it('limit caps the number of results', async () => {
    for (let i = 1; i <= 5; i++) await addTx(uid, `2026-11-0${i}T03:00:00Z`, { title: `Chi tiêu ${i}` });
    const res = await q('chi tieu', '&limit=2');
    expect(res.body.items).toHaveLength(2);
    expect(res.body.items.map((t: { title: string }) => t.title)).toEqual(['Chi tiêu 5', 'Chi tiêu 4']);
  });

  it('returns an empty list when nothing matches', async () => {
    await addTx(uid, '2026-11-01T03:00:00Z', {});
    const res = await q('khong co gi');
    expect(res.status).toBe(200);
    expect(res.body.items).toEqual([]);
  });

  it('another user never sees my transactions', async () => {
    await addTx(uid, '2026-11-01T03:00:00Z', { title: 'Bí mật của A' });
    const other = await registerUser(app, '0987654321');
    const res = await search('?q=bi%20mat', other.idToken);
    expect(res.status).toBe(200);
    expect(res.body.items).toEqual([]);
  });

  it('is not taken as GET /transactions/{id}', async () => {
    await addTx(uid, '2026-11-01T03:00:00Z', {});
    const res = await search('?q=giao');
    expect(res.status).toBe(200);
    expect(res.body.error).toBeUndefined();
  });

  it.each(['', '?q=', '?q=%20%20', '?q=abc&limit=0', '?q=abc&limit=201', '?q=abc&limit=x', `?q=${'a'.repeat(101)}`])(
    '422 validation_error for "%s"',
    async (query) => {
      const res = await search(query);
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('validation_error');
    },
  );

  it('401 without a token', async () => {
    expect((await request(app).get('/api/v1/transactions/search?q=abc')).status).toBe(401);
  });
});
