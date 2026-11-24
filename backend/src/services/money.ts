import { z } from 'zod';

/** Upper bound for any single amount (1.000 tỷ đồng); keeps sums far below Number.MAX_SAFE_INTEGER. */
export const MAX_AMOUNT = 1_000_000_000_000;

/** Money amount in whole dong: a positive integer. */
export const amountSchema = z.number().int().positive().max(MAX_AMOUNT);

/** Formats whole dong the Vietnamese way: `1250000` → `"1.250.000 đ"`. */
export function formatVnd(amount: number): string {
  const sign = amount < 0 ? '-' : '';
  const digits = String(Math.trunc(Math.abs(amount))).replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return `${sign}${digits} đ`;
}
