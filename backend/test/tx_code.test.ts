import { describe, expect, it } from 'vitest';
import { generateTxCode, TX_CODE_PATTERN } from '../src/services/tx_code';

describe('generateTxCode', () => {
  it('is SJ + yyMMdd + 6 uppercase alphanumerics', () => {
    const code = generateTxCode(new Date('2026-11-21T03:00:00Z'));
    expect(code).toMatch(TX_CODE_PATTERN);
    expect(code.slice(0, 8)).toBe('SJ261121');
  });

  it('uses the Vietnam date (UTC+7)', () => {
    // 2026-11-21 18:30 UTC is already 2026-11-22 01:30 in Vietnam.
    expect(generateTxCode(new Date('2026-11-21T18:30:00Z')).slice(0, 8)).toBe('SJ261122');
    expect(generateTxCode(new Date('2026-12-31T16:59:59Z')).slice(0, 8)).toBe('SJ261231');
    expect(generateTxCode(new Date('2026-12-31T17:00:00Z')).slice(0, 8)).toBe('SJ270101');
  });

  it('takes the suffix from the random source', () => {
    const seq = [0, 25, 26, 35, 1, 2];
    let i = 0;
    expect(generateTxCode(new Date('2026-11-21T03:00:00Z'), () => seq[i++] ?? 0)).toBe('SJ261121AZ09BC');
  });

  it('produces different codes', () => {
    const now = new Date();
    const codes = new Set(Array.from({ length: 50 }, () => generateTxCode(now)));
    expect(codes.size).toBe(50);
  });
});
