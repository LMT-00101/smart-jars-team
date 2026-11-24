import { describe, expect, it } from 'vitest';
import { amountSchema, formatVnd } from '../src/services/money';

describe('formatVnd', () => {
  it('groups thousands with dots and appends đ', () => {
    expect(formatVnd(0)).toBe('0 đ');
    expect(formatVnd(999)).toBe('999 đ');
    expect(formatVnd(1000)).toBe('1.000 đ');
    expect(formatVnd(1250000)).toBe('1.250.000 đ');
    expect(formatVnd(-50000)).toBe('-50.000 đ');
  });
});

describe('amountSchema', () => {
  it('accepts positive integers only', () => {
    expect(amountSchema.safeParse(1).success).toBe(true);
    expect(amountSchema.safeParse(50_000_000).success).toBe(true);
    for (const bad of [0, -1, 1.5, '1000', null, 1e13]) {
      expect(amountSchema.safeParse(bad).success).toBe(false);
    }
  });
});
