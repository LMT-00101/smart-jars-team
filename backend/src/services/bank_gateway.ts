/**
 * Connection to the banks behind linked cards. Swap the implementation to talk to a real bank.
 * The demo uses `MockBankGateway`.
 */

/** Simulated per-transaction limit of the bank (whole dong). Larger amounts are rejected. */
export const BANK_TX_LIMIT = 50_000_000;

export interface BankRequest {
  /** topup: debit the linked card; withdraw: credit it; transfer: pay someone (from a card or to a bank account). */
  kind: 'topup' | 'withdraw' | 'transfer';
  amount: number;
  bankBin: string;
  accountMasked: string;
}

export type BankRejectReason = 'bank_limit_exceeded';
export type BankResult = { approved: true } | { approved: false; reason: BankRejectReason };

export interface BankGateway {
  /** Asks the bank to debit (top-up) or credit (withdraw) the linked account. */
  process(req: BankRequest): Promise<BankResult>;
}

export interface MockBankGatewayOptions {
  /** Delay before answering, in ms. Default: random 1000–2000. */
  delayMs?: () => number;
  sleep?: (ms: number) => Promise<void>;
}

const defaultDelay = () => 1000 + Math.floor(Math.random() * 1001);
const defaultSleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

/** Demo bank: answers after 1–2 seconds, rejects amounts above `BANK_TX_LIMIT`. */
export class MockBankGateway implements BankGateway {
  private readonly delayMs: () => number;
  private readonly sleep: (ms: number) => Promise<void>;

  constructor(options: MockBankGatewayOptions = {}) {
    this.delayMs = options.delayMs ?? defaultDelay;
    this.sleep = options.sleep ?? defaultSleep;
  }

  async process(req: BankRequest): Promise<BankResult> {
    const delay = this.delayMs();
    if (delay > 0) await this.sleep(delay);
    if (req.amount > BANK_TX_LIMIT) return { approved: false, reason: 'bank_limit_exceeded' };
    return { approved: true };
  }
}
