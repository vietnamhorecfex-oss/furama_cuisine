/*
 * Furama Points, free of I/O: a bill's eligible amount makes whole points, the
 * member's tier multiplies them, and the result is rounded down once.
 * Example (the proposal's): 368,000 VND at 10,000 a point is 36; at ×1.2, 43.
 */

/** Points last this long from their bill. */
export const POINT_MONTHS = 12;
/** An Editor or Admin may take a bill's points back this long after it was typed in. */
export const REVOKE_DAYS = 7;
/** The card warns about points that end within this many days. */
export const EXPIRING_DAYS = 30;

/** A bill number as iPos prints it: letters, digits and . / _ - */
export const BILL_NO = /^[0-9A-Za-z./_-]{1,40}$/;

/** `rate` has two decimals (member_tiers.point_rate): counted in hundredths, so 10 × 1.1 is 11, not 11.000000000000002 or 10.999…. */
export function pointsFor(billVnd: number, vndPerPoint: number, rate: number): number {
  const base = Math.floor(billVnd / vndPerPoint);
  return Math.floor((base * Math.round(rate * 100)) / 100);
}

/** "368.000", "368,000 đ", "368000" → 368000; anything else (a decimal, no digits) → NaN. */
export function parseVnd(text: string): number {
  const digits = text.replace(/[\s.,]|đ|vnd/gi, '');
  return /^\d{1,10}$/.test(digits) ? Number(digits) : Number.NaN;
}
