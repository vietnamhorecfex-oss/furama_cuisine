/*
 * The tier rule, free of I/O: a member's check-ins in the last 12 months put
 * them in the highest tier whose threshold they reach. Names, thresholds and
 * gifts are data (member_tiers, /admin/settings/members).
 */
export const VISIT_WINDOW_MONTHS = 12;

/** The address the card's QR opens, less the origin; the app builds the same one (mobile/lib/member.dart). */
export const CHECK_IN_PATH = '/admin/check-in';

/** members.code: 12 characters of Crockford base32, as a booking reference. */
export const MEMBER_CODE = /^[0-9A-HJKMNP-TV-Z]{12}$/;

export type TierRule = { id: string; minVisits: number };

/** `tiers` by rising threshold, the first at 0 (the settings screen keeps it so). */
export function tierFor<T extends TierRule>(tiers: readonly T[], visits: number): { current: T; next: T | null } {
  const reached = tiers.filter((t) => t.minVisits <= visits);
  return { current: reached.at(-1) ?? tiers[0], next: tiers[reached.length] ?? null };
}

/** Check-ins that earn a tier's gift: the first tier starts at 0, and its gift comes with the first check-in. */
export const giftAt = (tier: TierRule): number => Math.max(1, tier.minVisits);
