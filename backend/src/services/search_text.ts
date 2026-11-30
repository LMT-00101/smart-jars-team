/**
 * Text normalization for search: lower case, Vietnamese diacritics removed (`đ` → `d`), whitespace collapsed.
 * "Chuyển  TIỀN" and "chuyen tien" both become "chuyen tien".
 */
export function normalizeSearch(text: string): string {
  return text
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

/** Digits of an amount query (`"200.000 đ"` → `"200000"`), or null when it is not a number. */
export function amountDigits(query: string): string | null {
  const digits = query.replace(/[.,\s]/g, '').replace(/(đ|d|vnd)$/i, '');
  return /^\d+$/.test(digits) ? digits : null;
}
