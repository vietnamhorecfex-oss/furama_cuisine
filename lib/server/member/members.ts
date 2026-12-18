import 'server-only';
import type { Pool } from 'pg';
import type { Db } from '@/db/client';
import { tierFor, VISIT_WINDOW_MONTHS } from '@/lib/members/tiers';
import { serviceDay } from '@/lib/reservations/lifecycle';
import { insertAudit, withTransaction, type AuditActor } from '@/lib/server/audit';
import { loadPoints, type MemberPoints } from './points';
import { listTiers, type MemberTier } from './settings';

/* A member's card: who they are, their tier, their gifts and their visits; and the few things they or staff may do to it. */

/** The check-ins that count ($2: today's service day): not taken back, in the last 12 months. */
export const COUNTED = `c.cancelled_at IS NULL AND c.service_day > $2::date - interval '${VISIT_WINDOW_MONTHS} months'`;

export type MemberReward = {
  id: string;
  tierId: string;
  giftVi: string;
  giftEn: string;
  expiresOn: string;
  redeemedOn: string | null;
  expired: boolean;
};
export type MemberVisit = { id: string; restaurantId: string; restaurantName: string; day: string };
export type MemberCard = {
  id: string;
  code: string;
  name: string;
  email: string | null;
  phone: string | null;
  since: string;
  visits: number;
  tier: MemberTier;
  next: MemberTier | null;
  tiers: MemberTier[];
  rewards: MemberReward[];
  history: MemberVisit[];
  points: MemberPoints;
};

const HISTORY = 30;
const DAY = (column: string) => `to_char(${column} AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD')`;

/** By id (the app's own session) or by code (the QR a member of staff scanned). */
export async function loadCard(db: Db, by: { id: string } | { code: string }, now = new Date()): Promise<MemberCard | null> {
  const { rows } = await db.query<Pick<MemberCard, 'id' | 'code' | 'name' | 'email' | 'phone' | 'since' | 'visits'>>(
    `SELECT m.id::text, m.code, m.name, m.email, m.phone_e164 AS phone, ${DAY('m.created_at')} AS since,
            (SELECT count(*)::int FROM member_check_ins c WHERE c.member_id = m.id AND ${COUNTED}) AS visits
       FROM members m WHERE ${'id' in by ? 'm.id = $1::bigint' : 'm.code = $1'}`,
    ['id' in by ? by.id : by.code, serviceDay(now)],
  );
  const member = rows[0];
  if (!member) return null;
  const tiers = await listTiers(db);
  const rewards = await db.query<MemberReward>(
    `SELECT id::text, tier_id AS "tierId", gift_vi AS "giftVi", gift_en AS "giftEn", ${DAY('expires_at')} AS "expiresOn",
            ${DAY('redeemed_at')} AS "redeemedOn", expires_at <= now() AS expired
       FROM member_rewards WHERE member_id = $1 ORDER BY issued_at DESC, id DESC`,
    [member.id],
  );
  const history = await db.query<MemberVisit>(
    `SELECT c.id::text, c.restaurant_id AS "restaurantId", r.name AS "restaurantName", to_char(c.service_day, 'YYYY-MM-DD') AS day
       FROM member_check_ins c JOIN restaurants r ON r.id = c.restaurant_id
      WHERE c.member_id = $1 AND c.cancelled_at IS NULL ORDER BY c.service_day DESC, c.id DESC LIMIT ${HISTORY}`,
    [member.id],
  );
  const { current, next } = tierFor(tiers, member.visits);
  return { ...member, tier: current, next, tiers, rewards: rewards.rows, history: history.rows, points: await loadPoints(db, member.id, now) };
}

/** `phone` is what the guest typed (unproved); a number proved by a code stays until a new one is proved. */
export async function updateProfile(db: Db, id: string, input: { name: string; phone: string | null }): Promise<void> {
  await db.query('UPDATE members SET name = $2, phone_e164 = CASE WHEN phone_verified THEN phone_e164 ELSE $3 END WHERE id = $1', [id, input.name, input.phone]);
}

/**
 * Everything about the member goes: sessions, check-ins and gifts by cascade, a pending code by address.
 * The audit row keeps the id alone, no name or address.
 */
export async function deleteMember(pool: Pool, actor: AuditActor | null, id: string): Promise<boolean> {
  return withTransaction(pool, async (client) => {
    const { rows } = await client.query<{ email: string | null; phone_e164: string | null }>('DELETE FROM members WHERE id = $1 RETURNING email, phone_e164', [id]);
    if (!rows[0]) return false;
    await client.query('DELETE FROM member_login_codes WHERE sent_to IN ($1, $2)', [rows[0].email, rows[0].phone_e164]);
    await insertAudit(client, actor, { action: 'member.delete', entityType: 'member', entityId: id });
    return true;
  });
}

export type MemberRow = { id: string; code: string; name: string; email: string | null; phone: string | null; since: string; visits: number; tierName: string };

/** The newest members, or those before `before` (an id); `visits` as on the card. */
export async function listMembers(db: Db, { before = null, limit = 50 }: { before?: string | null; limit?: number } = {}): Promise<{ rows: MemberRow[]; next: string | null }> {
  const rows = await memberRows(db, `($3::bigint IS NULL OR m.id < $3::bigint)`, limit + 1, before);
  return { rows: rows.slice(0, limit), next: rows.length > limit ? rows[limit - 1].id : null };
}

const FOUND = 20;

/** Staff look a member up by the card's code, the email, the phone or part of the name. */
export async function findMembers(db: Db, text: string): Promise<MemberRow[]> {
  const q = text.trim();
  if (q.length < 2) return [];
  const digits = q.replace(/\D/g, '').replace(/^(84|0)/, '');
  const like = (s: string) => `%${s.replace(/[\\%_]/g, '\\$&')}%`;
  return memberRows(
    db,
    `(m.code = $3 OR m.email ILIKE $4 OR m.name ILIKE $4 OR ($5 <> '' AND m.phone_e164 LIKE '%' || $5))`,
    FOUND,
    q.replace(/[\s-]/g, '').toUpperCase(),
    like(q),
    digits.length >= 6 ? digits : '',
  );
}

async function memberRows(db: Db, where: string, limit: number, ...params: unknown[]): Promise<MemberRow[]> {
  const { rows } = await db.query<Omit<MemberRow, 'tierName'>>(
    `SELECT m.id::text, m.code, m.name, m.email, m.phone_e164 AS phone, ${DAY('m.created_at')} AS since,
            (SELECT count(*)::int FROM member_check_ins c WHERE c.member_id = m.id AND ${COUNTED}) AS visits
       FROM members m WHERE ${where} ORDER BY m.id DESC LIMIT $1`,
    [limit, serviceDay(), ...params],
  );
  const tiers = await listTiers(db);
  return rows.map((r) => ({ ...r, tierName: tierFor(tiers, r.visits).current.name }));
}
