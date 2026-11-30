import { describe, expect, it } from 'vitest';
import { BANK_TX_LIMIT, MockBankGateway, type BankRequest } from '../src/services/bank_gateway';

const req = (amount: number): BankRequest => ({
  kind: 'topup',
  amount,
  bankBin: '970436',
  accountMasked: '****6789',
});

describe('MockBankGateway', () => {
  const instant = new MockBankGateway({ delayMs: () => 0 });

  it('approves up to 50.000.000 đ', async () => {
    expect(BANK_TX_LIMIT).toBe(50_000_000);
    expect(await instant.process(req(1))).toEqual({ approved: true });
    expect(await instant.process(req(50_000_000))).toEqual({ approved: true });
  });

  it('rejects more than 50.000.000 đ', async () => {
    expect(await instant.process(req(50_000_001))).toEqual({ approved: false, reason: 'bank_limit_exceeded' });
  });

  it('waits 1–2 seconds by default', async () => {
    const waits: number[] = [];
    const gateway = new MockBankGateway({
      sleep: async (ms) => {
        waits.push(ms);
      },
    });
    for (let i = 0; i < 50; i++) await gateway.process(req(1000));
    expect(waits).toHaveLength(50);
    for (const ms of waits) {
      expect(ms).toBeGreaterThanOrEqual(1000);
      expect(ms).toBeLessThanOrEqual(2000);
    }
  });
});
