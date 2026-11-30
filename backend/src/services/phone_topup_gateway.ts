/**
 * Connection to the mobile carriers for phone top-ups. Swap the implementation to talk to a real
 * provider. The demo uses `MockPhoneTopupGateway`.
 */
import type { Carrier } from './carriers';

export interface PhoneTopupRequest {
  phone: string;
  carrier: Carrier;
  amount: number;
}

export type PhoneTopupRejectReason = 'carrier_rejected';
export type PhoneTopupResult = { approved: true } | { approved: false; reason: PhoneTopupRejectReason };

export interface PhoneTopupGateway {
  process(req: PhoneTopupRequest): Promise<PhoneTopupResult>;
}

/** Demo carrier: refuses numbers ending in `0000` (to show a failed top-up), accepts the rest at once. */
export class MockPhoneTopupGateway implements PhoneTopupGateway {
  static readonly REJECTED_SUFFIX = '0000';

  process(req: PhoneTopupRequest): Promise<PhoneTopupResult> {
    return Promise.resolve(
      req.phone.endsWith(MockPhoneTopupGateway.REJECTED_SUFFIX)
        ? { approved: false, reason: 'carrier_rejected' }
        : { approved: true },
    );
  }
}
