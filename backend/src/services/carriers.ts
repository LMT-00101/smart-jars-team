/**
 * Vietnamese mobile carriers by number prefix (first 3 digits) and the top-up face values.
 * The app keeps an identical table in lib/core/carriers.dart to show the carrier while typing.
 */

export const CARRIER_PREFIXES = {
  Viettel: ['086', '096', '097', '098', '032', '033', '034', '035', '036', '037', '038', '039'],
  Vinaphone: ['088', '091', '094', '081', '082', '083', '084', '085'],
  MobiFone: ['089', '090', '093', '070', '076', '077', '078', '079'],
  Vietnamobile: ['092', '052', '056', '058'],
  Gmobile: ['099', '059'],
} as const;

export type Carrier = keyof typeof CARRIER_PREFIXES;

/** Allowed top-up amounts (whole dong). */
export const TOPUP_AMOUNTS = [10_000, 20_000, 50_000, 100_000, 200_000, 500_000] as const;

/** Carrier of a 10-digit number starting with 0, or null when the prefix is unknown. */
export function carrierOf(phone: string): Carrier | null {
  const prefix = phone.slice(0, 3);
  for (const [carrier, prefixes] of Object.entries(CARRIER_PREFIXES) as [Carrier, readonly string[]][]) {
    if (prefixes.includes(prefix)) return carrier;
  }
  return null;
}
