import { randomInt } from 'node:crypto';

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
/** Vietnam is UTC+7 all year (no DST). */
const VN_OFFSET_MS = 7 * 60 * 60 * 1000;

export const TX_CODE_PATTERN = /^SJ\d{6}[A-Z0-9]{6}$/;

/**
 * Transaction code: `SJ` + yyMMdd (Vietnam date) + 6 random characters `[A-Z0-9]`,
 * e.g. `SJ261121K7Q2ZD`. `random(n)` returns an integer in [0, n) (injectable for tests).
 */
export function generateTxCode(now: Date, random: (n: number) => number = randomInt): string {
  const vn = new Date(now.getTime() + VN_OFFSET_MS);
  const pad = (n: number) => String(n).padStart(2, '0');
  const date = `${pad(vn.getUTCFullYear() % 100)}${pad(vn.getUTCMonth() + 1)}${pad(vn.getUTCDate())}`;
  let suffix = '';
  for (let i = 0; i < 6; i++) suffix += ALPHABET[random(ALPHABET.length)];
  return `SJ${date}${suffix}`;
}
