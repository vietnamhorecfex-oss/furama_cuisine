import 'server-only';
import type { Pool, PoolClient } from 'pg';
import type { Db } from '@/db/client';
import { EXPIRING_DAYS, POINT_MONTHS, REVOKE_DAYS, pointsFor } from '@/lib/members/points';
import { insertAudit, withTransaction, type AuditActor } from '@/lib/server/audit';

/*
 * Furama Points: a bill the front desk types in at the check-in earns points,
 * usable at once (owner's ruling, 2026-12-18). An Editor or Admin takes them
 * back within REVOKE_DAYS, with a reason; the row stays, marked. Points end
 * POINT_MONTHS after their bill; nothing spends them yet (rewards come next),
 * so the balance is the sum of the bills neither taken back nor ended.
 *
 * shortcut: the desk types the bill, Finance checks it against iPos each day; replace with iPos's own feed when it has one.
 */

export type PointsBill = {
  id: string;
  restaurantName: string;
  day: string;
  billNo: string;
  billVnd: number;
  points: number;
  expiresOn: string;
  revoked: boolean;
  /** Still within the days staff may take it back. */
  revocable: boolean;
};
export type MemberPoints = { balance: number; expiring: number; expiringOn: string | null; bills: PointsBill[] };

const ACTIVE = 'p.revoked_at IS NULL AND p.expires_at > $2';
const DAY = (column: string) => `to_char(${column} AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD')`;

/** Is this bill number already on a card at this restaurant? Asked before anything is written, so a refusal writes nothing. */
export async function billTaken(client: PoolClient, restaurantId: string, billNo: string): Promise<boolean> {
  const { rowCount } = await client.query('SELECT 1 FROM member_points WHERE restaurant_id = $1 AND bill_no = $2 AND revoked_at IS NULL', [restaurantId, billNo]);
  return Boolean(rowCount);
}

/** Inside the check-in's transaction, the member's row already locked. `rate`: the tier the guest had before this visit. */
export async function earnPoints(
  client: PoolClient,
  actor: AuditActor,
  input: { memberId: string; restaurantId: string; billNo: string; billVnd: number; rate: number },
  now: Date,
): Promise<number> {
  const { rows } = await client.query<{ vnd: number }>('SELECT vnd_per_point AS vnd FROM member_settings');
  const points = pointsFor(input.billVnd, rows[0].vnd, input.rate);
  await client.query(
    `INSERT INTO member_points (member_id, restaurant_id, bill_no, bill_vnd, points, at, expires_at, staff_id, staff_name)
     VALUES ($1, $2, $3, $4, $5, $6, $6::timestamptz + make_interval(months => ${POINT_MONTHS}), $7, $8)`,
    [input.memberId, input.restaurantId, input.billNo, input.billVnd, points, now, actor.id, actor.name ?? actor.email],
  );
  await insertAudit(client, actor, {
    action: 'member.points',
    entityType: 'member',
    entityId: input.memberId,
    after: { restaurant: input.restaurantId, bill: input.billNo, vnd: input.billVnd, points },
  });
  return points;
}

/** A wrong bill, a refund, the wrong card: within REVOKE_DAYS of being typed in. Later, or twice, is not_found. */
export async function revokePoints(
  pool: Pool,
  actor: AuditActor,
  input: { id: string; reason: string },
  now = new Date(),
): Promise<{ ok: true; data: null } | { ok: false; code: 'not_found' }> {
  return withTransaction(pool, async (client) => {
    const owner = await client.query<{ id: string }>('SELECT member_id::text AS id FROM member_points WHERE id = $1', [input.id]);
    if (!owner.rows[0]) return { ok: false as const, code: 'not_found' as const };
    await client.query('SELECT 1 FROM members WHERE id = $1 FOR UPDATE', [owner.rows[0].id]);
    const { rows } = await client.query<{ restaurant_id: string; bill_no: string; points: number }>(
      `UPDATE member_points SET revoked_at = $3, revoked_by = $4, revoked_name = $5, revoke_reason = $2
        WHERE id = $1 AND revoked_at IS NULL AND at > $3::timestamptz - make_interval(days => ${REVOKE_DAYS})
        RETURNING restaurant_id, bill_no, points`,
      [input.id, input.reason, now, actor.id, actor.name ?? actor.email],
    );
    if (!rows[0]) return { ok: false as const, code: 'not_found' as const };
    await insertAudit(client, actor, {
      action: 'member.points_revoke',
      entityType: 'member',
      entityId: owner.rows[0].id,
      before: { restaurant: rows[0].restaurant_id, bill: rows[0].bill_no, points: rows[0].points },
      after: { reason: input.reason },
    });
    return { ok: true as const, data: null };
  });
}

/** The card's points: the balance, what ends within EXPIRING_DAYS, and the last bills (taken-back ones too, marked). */
export async function loadPoints(db: Db, memberId: string, now = new Date()): Promise<MemberPoints> {
  const sums = await db.query<{ balance: number; expiring: number; expiringOn: string | null }>(
    `SELECT coalesce(sum(p.points), 0)::int AS balance,
            coalesce(sum(p.points) FILTER (WHERE p.expires_at <= $2::timestamptz + make_interval(days => ${EXPIRING_DAYS})), 0)::int AS expiring,
            ${DAY('min(p.expires_at) FILTER (WHERE p.points > 0)')} AS "expiringOn"
       FROM member_points p WHERE p.member_id = $1 AND ${ACTIVE}`,
    [memberId, now],
  );
  const bills = await db.query<PointsBill>(
    `SELECT p.id::text, r.name AS "restaurantName", ${DAY('p.at')} AS day, p.bill_no AS "billNo", p.bill_vnd::float8 AS "billVnd", p.points,
            ${DAY('p.expires_at')} AS "expiresOn", p.revoked_at IS NOT NULL AS revoked,
            p.revoked_at IS NULL AND p.at > $2::timestamptz - make_interval(days => ${REVOKE_DAYS}) AS revocable
       FROM member_points p JOIN restaurants r ON r.id = p.restaurant_id
      WHERE p.member_id = $1 ORDER BY p.at DESC, p.id DESC LIMIT 30`,
    [memberId, now],
  );
  const s = sums.rows[0];
  return { balance: s.balance, expiring: s.expiring, expiringOn: s.balance > 0 ? s.expiringOn : null, bills: bills.rows };
}

export type PointsReportRow = {
  day: string;
  time: string;
  restaurant: string;
  billNo: string;
  billVnd: number;
  points: number;
  memberCode: string;
  staff: string;
  revokedOn: string | null;
  revokedBy: string | null;
  reason: string | null;
};

/** Finance's daily check against iPos: every bill typed in from `from` to `to` (service days, inclusive), taken-back ones included. */
export async function pointsReport(db: Db, from: string, to: string): Promise<PointsReportRow[]> {
  const { rows } = await db.query<PointsReportRow>(
    `SELECT ${DAY('p.at')} AS day, to_char(p.at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'HH24:MI') AS time, r.name AS restaurant, p.bill_no AS "billNo",
            p.bill_vnd::float8 AS "billVnd", p.points, m.code AS "memberCode", p.staff_name AS staff,
            ${DAY('p.revoked_at')} AS "revokedOn", p.revoked_name AS "revokedBy", p.revoke_reason AS reason
       FROM member_points p JOIN restaurants r ON r.id = p.restaurant_id JOIN members m ON m.id = p.member_id
      WHERE (p.at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date BETWEEN $1::date AND $2::date
      ORDER BY p.at, p.id`,
    [from, to],
  );
  return rows;
}
