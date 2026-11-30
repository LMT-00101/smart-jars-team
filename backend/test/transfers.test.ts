import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { db } from '../src/config/firebase';
import { fakeClock, instantBank, linkBank, readBalances, registerUser, resetEmulators, setBalances } from './helpers';

const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

const A_PHONE = '0912345678';
const B_PHONE = '0987654321';

describe('POST /api/v1/transfers', () => {
  let app: ReturnType<typeof createApp>;
  let bank: ReturnType<typeof instantBank>;
  let a: { idToken: string; uid: string };
  let b: { idToken: string; uid: string };
  let travel: string; // savings jar of A
  let essentials: string; // non-savings jar of A

  const send = (token: string, body: object) =>
    request(app).post('/api/v1/transfers').set(auth(token)).send(body);
  const countDocs = async (uid: string, sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).count().get()).data().count;
  const docs = async (uid: string, sub: string) =>
    (await db.collection(`users/${uid}/${sub}`).get()).docs.map((d) => ({ id: d.id, ...d.data() }));
  const toB = { kind: 'user', accountNo: B_PHONE };
  const toBank = {
    kind: 'bank',
    bankBin: '970418',
    bankShortName: 'BIDV',
    accountNumber: '1234567890123',
    holderName: 'Tran Thi B',
  };

  beforeEach(async () => {
    await resetEmulators();
    bank = instantBank();
    app = createApp({ clock: fakeClock(new Date('2026-11-21T03:00:00Z')), bankGateway: bank });
    a = await registerUser(app, A_PHONE, 'Nguyễn Văn A');
    b = await registerUser(app, B_PHONE, 'Trần Thị B');
    const jars = await request(app).get('/api/v1/jars').set(auth(a.idToken)).expect(200);
    const byName = (n: string) => (jars.body as { id: string; name: string }[]).find((j) => j.name === n)!.id;
    travel = byName('Du lịch');
    essentials = byName('Thiết yếu');
  });

  describe('to another Smart Jars user', () => {
    it('looks the recipient up by the real phone number (accounts/{phone}) and moves the money', async () => {
      // The account document is keyed by the phone, which is also the profile's accountNo.
      const account = await db.collection('accounts').doc(B_PHONE).get();
      expect(account.get('uid')).toBe(b.uid);
      expect((await db.collection('users').doc(b.uid).get()).get('accountNo')).toBe(B_PHONE);

      await setBalances(a.uid, { wallet: 500_000 });
      await setBalances(b.uid, { wallet: 10_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: toB, amount: 200_000, note: 'Trả tiền ăn' });

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({
        type: 'p2pOut',
        title: 'Chuyển tiền đến Trần Thị B',
        amount: 200_000,
        direction: 'out',
        status: 'success',
        source: { kind: 'wallet', id: null, label: 'Ví' },
        target: { kind: 'user', id: B_PHONE, label: 'Trần Thị B' },
        note: 'Trả tiền ăn',
        failureReason: null,
      });
      expect((await readBalances(a.uid)).wallet).toBe(300_000);
      expect((await readBalances(b.uid)).wallet).toBe(210_000);
      expect(bank.requests).toHaveLength(0);

      const bTx = await docs(b.uid, 'transactions');
      expect(bTx).toHaveLength(1);
      expect(bTx[0]).toMatchObject({
        type: 'p2pIn',
        title: 'Nhận tiền từ Nguyễn Văn A',
        amount: 200_000,
        direction: 'in',
        status: 'success',
        source: { kind: 'user', id: A_PHONE, label: 'Nguyễn Văn A' },
        target: { kind: 'wallet', id: null, label: 'Ví' },
        note: 'Trả tiền ăn',
      });
      expect(await docs(b.uid, 'notifications')).toMatchObject([
        {
          title: 'Nhận tiền',
          body: `Bạn nhận 200.000 đ từ Nguyễn Văn A (${A_PHONE}). Lời nhắn: Trả tiền ăn.`,
          read: false,
          txId: bTx[0]!.id,
        },
      ]);
      expect(await docs(a.uid, 'notifications')).toMatchObject([
        {
          title: 'Chuyển tiền thành công',
          body: `Đã chuyển 200.000 đ từ Ví đến Trần Thị B (${B_PHONE}).`,
          txId: res.body.id,
        },
      ]);
    });

    it('sends from a savings jar', async () => {
      await setBalances(a.uid, { jars: { [travel]: 100_000 } });
      const res = await send(a.idToken, { from: { kind: 'jar', id: travel }, to: toB, amount: 100_000 });
      expect(res.status).toBe(201);
      expect(res.body.source).toEqual({ kind: 'jar', id: travel, label: 'Du lịch' });
      expect((await readBalances(a.uid)).jars[travel]).toBe(0);
      expect((await readBalances(b.uid)).wallet).toBe(100_000);
    });

    it('400 jar_not_savings from a non-savings jar; nothing recorded', async () => {
      await setBalances(a.uid, { jars: { [essentials]: 100_000 } });
      const res = await send(a.idToken, { from: { kind: 'jar', id: essentials }, to: toB, amount: 1_000 });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('jar_not_savings');
      expect(await countDocs(a.uid, 'transactions')).toBe(0);
      expect((await readBalances(b.uid)).wallet).toBe(0);
    });

    it('sends from a linked card: the bank is asked, app balances of the sender do not change', async () => {
      const cardId = await linkBank(app, a.idToken);
      await setBalances(a.uid, { wallet: 7_000 });
      const res = await send(a.idToken, { from: { kind: 'bank', linkedBankId: cardId }, to: toB, amount: 300_000 });

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({
        type: 'p2pOut',
        status: 'success',
        source: { kind: 'bank', id: cardId, label: 'Vietcombank ****6789' },
      });
      expect(bank.requests).toEqual([
        { kind: 'transfer', amount: 300_000, bankBin: '970436', accountMasked: '****6789' },
      ]);
      expect((await readBalances(a.uid)).wallet).toBe(7_000);
      expect((await readBalances(b.uid)).wallet).toBe(300_000);
    });

    it('card above the bank limit → 201 failed; recipient gets nothing', async () => {
      const cardId = await linkBank(app, a.idToken);
      const res = await send(a.idToken, { from: { kind: 'bank', linkedBankId: cardId }, to: toB, amount: 50_000_001 });

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({ type: 'p2pOut', status: 'failed', failureReason: 'bank_limit_exceeded' });
      expect((await readBalances(b.uid)).wallet).toBe(0);
      expect(await countDocs(b.uid, 'transactions')).toBe(0);
      expect(await countDocs(b.uid, 'notifications')).toBe(0);
      expect(await docs(a.uid, 'notifications')).toMatchObject([{ title: 'Chuyển tiền thất bại' }]);
    });

    it('wallet → user is internal: no bank limit', async () => {
      await setBalances(a.uid, { wallet: 60_000_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: toB, amount: 55_000_000 });
      expect(res.body.status).toBe('success');
      expect((await readBalances(b.uid)).wallet).toBe(55_000_000);
    });

    it('400 insufficient_balance; nothing recorded on either side', async () => {
      await setBalances(a.uid, { wallet: 100_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: toB, amount: 100_001 });

      expect(res.status).toBe(400);
      expect(res.body.error).toBe('insufficient_balance');
      expect((await readBalances(a.uid)).wallet).toBe(100_000);
      expect((await readBalances(b.uid)).wallet).toBe(0);
      for (const uid of [a.uid, b.uid]) {
        expect(await countDocs(uid, 'transactions')).toBe(0);
        expect(await countDocs(uid, 'notifications')).toBe(0);
      }
    });

    it('404 account_not_found for a number nobody registered', async () => {
      await setBalances(a.uid, { wallet: 100_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: { kind: 'user', accountNo: '0900000000' }, amount: 1_000 });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('account_not_found');
      expect((await readBalances(a.uid)).wallet).toBe(100_000);
      expect(await countDocs(a.uid, 'transactions')).toBe(0);
    });

    it('400 self_transfer to my own number', async () => {
      await setBalances(a.uid, { wallet: 100_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: { kind: 'user', accountNo: A_PHONE }, amount: 1_000 });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('self_transfer');
      expect((await readBalances(a.uid)).wallet).toBe(100_000);
      expect(await countDocs(a.uid, 'transactions')).toBe(0);
    });

    it('two concurrent transfers never make the balance negative', async () => {
      await setBalances(a.uid, { wallet: 100_000 });
      const body = { from: { kind: 'wallet' }, to: toB, amount: 70_000 };
      const results = await Promise.all([send(a.idToken, body), send(a.idToken, body)]);

      expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
      expect(results.find((r) => r.status === 400)?.body.error).toBe('insufficient_balance');
      expect((await readBalances(a.uid)).wallet).toBe(30_000);
      expect((await readBalances(b.uid)).wallet).toBe(70_000);
      expect(await countDocs(a.uid, 'transactions')).toBe(1);
      expect(await countDocs(b.uid, 'transactions')).toBe(1);
    });

    it('A→B and B→A at the same time: both succeed, total money unchanged', async () => {
      await setBalances(a.uid, { wallet: 300_000 });
      await setBalances(b.uid, { wallet: 200_000 });
      const results = await Promise.all([
        send(a.idToken, { from: { kind: 'wallet' }, to: toB, amount: 120_000 }),
        send(b.idToken, { from: { kind: 'wallet' }, to: { kind: 'user', accountNo: A_PHONE }, amount: 50_000 }),
      ]);

      expect(results.map((r) => r.status)).toEqual([201, 201]);
      const [balA, balB] = [(await readBalances(a.uid)).wallet, (await readBalances(b.uid)).wallet];
      expect(balA).toBe(300_000 - 120_000 + 50_000);
      expect(balB).toBe(200_000 + 120_000 - 50_000);
      expect(balA + balB).toBe(500_000);
      expect(await countDocs(a.uid, 'transactions')).toBe(2);
      expect(await countDocs(b.uid, 'transactions')).toBe(2);
    }, 30_000);
  });

  describe('to a bank account', () => {
    it('sends from the wallet through the bank', async () => {
      await setBalances(a.uid, { wallet: 1_000_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: toBank, amount: 400_000 });

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({
        type: 'bankTransfer',
        title: 'Chuyển tiền đến TRAN THI B (BIDV)',
        direction: 'out',
        status: 'success',
        source: { kind: 'wallet', id: null, label: 'Ví' },
        target: { kind: 'bank', id: '970418', label: 'BIDV ****0123' },
      });
      expect(JSON.stringify(res.body)).not.toContain('1234567890123');
      expect(bank.requests).toEqual([
        { kind: 'transfer', amount: 400_000, bankBin: '970418', accountMasked: '****0123' },
      ]);
      expect((await readBalances(a.uid)).wallet).toBe(600_000);
    });

    it('above 50.000.000 đ → 201 failed, balance unchanged, failure notification', async () => {
      await setBalances(a.uid, { jars: { [travel]: 80_000_000 } });
      const res = await send(a.idToken, { from: { kind: 'jar', id: travel }, to: toBank, amount: 50_000_001 });

      expect(res.status).toBe(201);
      expect(res.body).toMatchObject({ type: 'bankTransfer', status: 'failed', failureReason: 'bank_limit_exceeded' });
      expect((await readBalances(a.uid)).jars[travel]).toBe(80_000_000);
      expect(await docs(a.uid, 'notifications')).toMatchObject([
        {
          title: 'Chuyển tiền thất bại',
          body: 'Ngân hàng từ chối chuyển 50.000.001 đ đến TRAN THI B - BIDV ****0123: vượt hạn mức 50.000.000 đ/giao dịch.',
        },
      ]);
    });

    it('400 insufficient_balance before asking the bank', async () => {
      await setBalances(a.uid, { wallet: 1_000 });
      const res = await send(a.idToken, { from: { kind: 'wallet' }, to: toBank, amount: 2_000 });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('insufficient_balance');
      expect(bank.requests).toHaveLength(0);
      expect(await countDocs(a.uid, 'transactions')).toBe(0);
    });
  });

  describe('errors', () => {
    it('404 linked_bank_not_found for an unknown card', async () => {
      const res = await send(a.idToken, { from: { kind: 'bank', linkedBankId: 'nope' }, to: toB, amount: 1_000 });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('linked_bank_not_found');
    });

    it('404 jar_not_found for an unknown jar', async () => {
      const res = await send(a.idToken, { from: { kind: 'jar', id: 'nope' }, to: toB, amount: 1_000 });
      expect(res.status).toBe(404);
      expect(res.body.error).toBe('jar_not_found');
    });

    it.each([
      ['non-integer amount', { from: { kind: 'wallet' }, to: toB, amount: 1000.5 }],
      ['zero amount', { from: { kind: 'wallet' }, to: toB, amount: 0 }],
      ['bad account number', { from: { kind: 'wallet' }, to: { kind: 'user', accountNo: '123' }, amount: 1000 }],
      ['unknown target kind', { from: { kind: 'wallet' }, to: { kind: 'card' }, amount: 1000 }],
      ['bad bank account number', { from: { kind: 'wallet' }, to: { ...toBank, accountNumber: 'abc' }, amount: 1000 }],
      ['extra field', { from: { kind: 'wallet' }, to: toB, amount: 1000, fee: 1 }],
    ])('422 validation_error: %s', async (_name, body) => {
      const res = await send(a.idToken, body);
      expect(res.status).toBe(422);
      expect(res.body.error).toBe('validation_error');
    });

    it('401 without a token', async () => {
      const res = await request(app).post('/api/v1/transfers').send({ from: { kind: 'wallet' }, to: toB, amount: 1000 });
      expect(res.status).toBe(401);
    });
  });
});
