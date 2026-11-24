import { env } from './config/env';
import { MockBankGateway, type BankGateway } from './services/bank_gateway';
import { systemClock, type Clock } from './services/clock';
import { FirebasePasswordAdmin, type PasswordAdmin } from './services/password_admin';
import { MockPhoneTopupGateway, type PhoneTopupGateway } from './services/phone_topup_gateway';
import {
  GeminiReceiptOcr,
  RECEIPT_MODEL,
  UnconfiguredReceiptOcr,
  type ReceiptOcr,
} from './services/receipt_ai';
import { MockSmsGateway, type SmsGateway } from './services/sms_gateway';

/** Replaceable collaborators of the app (overridden in tests). */
export interface AppDeps {
  smsGateway: SmsGateway;
  bankGateway: BankGateway;
  clock: Clock;
  receiptOcr: ReceiptOcr;
  phoneTopupGateway: PhoneTopupGateway;
  passwordAdmin: PasswordAdmin;
}

/** Gemini when GEMINI_API_KEY is set, otherwise every scan answers 503 `ocr_unavailable`. */
function defaultReceiptOcr(): ReceiptOcr {
  return env.GEMINI_API_KEY
    ? new GeminiReceiptOcr(env.GEMINI_API_KEY, env.GEMINI_MODEL ?? RECEIPT_MODEL)
    : new UnconfiguredReceiptOcr();
}

export function defaultDeps(overrides: Partial<AppDeps> = {}): AppDeps {
  return {
    smsGateway: overrides.smsGateway ?? new MockSmsGateway(),
    bankGateway: overrides.bankGateway ?? new MockBankGateway(),
    clock: overrides.clock ?? systemClock,
    receiptOcr: overrides.receiptOcr ?? defaultReceiptOcr(),
    phoneTopupGateway: overrides.phoneTopupGateway ?? new MockPhoneTopupGateway(),
    passwordAdmin: overrides.passwordAdmin ?? new FirebasePasswordAdmin(),
  };
}
