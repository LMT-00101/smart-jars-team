/** Sends OTP codes by SMS. Swap the implementation to use a real SMS provider. */
export interface SmsGateway {
  /**
   * Delivers `code` to `phone`. A mock gateway returns the code as `demoCode` so the app
   * can show it; a real gateway must return `{}`.
   */
  sendOtp(phone: string, code: string): Promise<{ demoCode?: string }>;
}

/** Demo gateway: sends nothing and hands the code back to the caller. */
export class MockSmsGateway implements SmsGateway {
  async sendOtp(_phone: string, code: string): Promise<{ demoCode?: string }> {
    return { demoCode: code };
  }
}
