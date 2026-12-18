import 'server-only';
import type { Pool, PoolClient } from 'pg';
import type { Db } from '@/db/client';
import { giftAt, tierFor } from '@/lib/members/tiers';
import { serviceDay } from '@/lib/reservations/lifecycle';
import { insertAudit, withTransaction, type AuditActor } from '@/lib/server/audit';
import { transitionReservation } from '@/lib/server/booking/reservations';
import { COUNTED } from './members';
import { billTaken, earnPoints } from './points';
import { listTiers } from './settings';

/*
 * The front desk's side: a guest shows the QR, a member of staff checks them
 * in. One check-in a day per restaurant, held by a unique index, so a second
 * scan counts nothing. Every write locks the member's row first: two desks
 * scanning the same card at once count and give gifts one after the other.
 * A bill typed in with the scan earns points (./points.ts), at the tier the
 * guest had before this visit; a second bill the same day earns too.
 */

export type CheckInResult =
  | {
      ok: true;
      data: {
        visits: number;
        tierName: string;
        tierUp: boolean;
        gifts: string[];
        seated: string | null;
        /** The points the bill earned, or null without a bill. */
        points: number | null;
        /** With a second bill the same day: the first check-in's time (HH:MM), the visit not counted again. */
        visitedAt: string | null;
      };
    }
  | { ok: false; code: 'not_found' }
  /** This restaurant's bill number is on a card already. Nothing is written. */
  | { ok: false; code: 'bill_taken' }
  /** Already checked in here today, at `at` (HH:MM in Da Nang). */
  | { ok: false; code: 'duplicate'; params: { at: string } };

async function lockMember(client: PoolClient, where: string, value: string): Promise<string | null> {
  const { rows } = await client.query<{ id: string }>(`SELECT id::text FROM members WHERE ${where} = $1 FOR UPDATE`, [value]);
  return rows[0]?.id ?? null;
}

async function countVisits(client: PoolClient, memberId: string, day: string): Promise<number> {
  const { rows } = await client.query<{ n: number }>(`SELECT count(*)::int AS n FROM member_check_ins c WHERE c.member_id = $1 AND ${COUNTED}`, [memberId, day]);
  return rows[0].n;
}

export async function checkIn(
  pool: Pool,
  actor: AuditActor,
  input: { memberCode: string; restaurantId: string; bill?: { no: string; vnd: number } },
  now = new Date(),
): Promise<CheckInResult> {
  const day = serviceDay(now);
  const name = actor.name ?? actor.email;
  const result = await withTransaction(pool, async (client): Promise<CheckInResult & { memberId?: string }> => {
    const memberId = await lockMember(client, 'code', input.memberCode);
    const takesPart = await client.query('SELECT 1 FROM member_restaurants, member_settings WHERE restaurant_id = $1 AND enabled', [input.restaurantId]);
    if (!memberId || !takesPart.rowCount) return { ok: false, code: 'not_found' };
    if (input.bill && (await billTaken(client, input.restaurantId, input.bill.no))) return { ok: false, code: 'bill_taken' };
    const tiers = await listTiers(client);
    const before = await countVisits(client, memberId, day);
    const earn = async () =>
      input.bill
        ? earnPoints(client, actor, { memberId, restaurantId: input.restaurantId, billNo: input.bill.no, billVnd: input.bill.vnd, rate: tierFor(tiers, before).current.pointRate }, now)
        : null;

    const added = await client.query(
      `INSERT INTO member_check_ins (member_id, restaurant_id, service_day, at, staff_id, staff_name) VALUES ($1, $2, $3::date, $4, $5, $6)
       ON CONFLICT (member_id, restaurant_id, service_day) WHERE cancelled_at IS NULL DO NOTHING`,
      [memberId, input.restaurantId, day, now, actor.id, name],
    );
    if (!added.rowCount) {
      const { rows } = await client.query<{ at: string }>(
        `SELECT to_char(at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'HH24:MI') AS at FROM member_check_ins
          WHERE member_id = $1 AND restaurant_id = $2 AND service_day = $3::date AND cancelled_at IS NULL`,
        [memberId, input.restaurantId, day],
      );
      if (!input.bill) return { ok: false, code: 'duplicate', params: { at: rows[0].at } };
      const tier = tierFor(tiers, before).current;
      return { ok: true, memberId, data: { visits: before, tierName: tier.name, tierUp: false, gifts: [], seated: null, points: await earn(), visitedAt: rows[0].at } };
    }

    const visits = await countVisits(client, memberId, day);
    const gifts: string[] = [];
    for (const tier of tiers) {
      if (!tier.giftVi || visits < giftAt(tier)) continue;
      const given = await client.query(
        `INSERT INTO member_rewards (member_id, tier_id, gift_vi, gift_en, issued_at, expires_at)
         VALUES ($1, $2, $3, $4, $6::timestamptz, $6::timestamptz + make_interval(days => $5)) ON CONFLICT (member_id, tier_id) DO NOTHING`,
        [memberId, tier.id, tier.giftVi, tier.giftEn, tier.giftDays, now],
      );
      if (given.rowCount) gifts.push(tier.giftVi);
    }
    await insertAudit(client, actor, { action: 'member.check_in', entityType: 'member', entityId: memberId, after: { restaurant: input.restaurantId, day } });
    const points = await earn();
    const tier = tierFor(tiers, visits).current;
    return { ok: true, memberId, data: { visits, tierName: tier.name, tierUp: tier.id !== tierFor(tiers, before).current.id, gifts, seated: null, points, visitedAt: null } };
  }).catch((err: unknown) => {
    // Two desks typed the same bill for two cards at once: the unique index let one through, and the other wrote nothing.
    if ((err as { constraint?: string }).constraint === 'member_points_bill_idx') return { ok: false as const, code: 'bill_taken' as const };
    throw err;
  });
  if (!result.ok) return result;
  if (result.data.visitedAt) return { ok: true, data: result.data };
  return { ok: true, data: { ...result.data, seated: await seatBooking(pool, actor, result.memberId!, input.restaurantId, now) } };
}

/**
 * The guest is here, so their confirmed booking of today at this restaurant becomes "Đã đến", found by the
 * member's email or phone. After the check-in has committed: whatever the booking says, the visit counts.
 * Returns the booking's reference, or null when there is none to mark.
 */
async function seatBooking(pool: Pool, actor: AuditActor, memberId: string, restaurantId: string, now: Date): Promise<string | null> {
  try {
    const { rows } = await pool.query<{ id: string; version: number; reference: string }>(
      `SELECT r.id::text, r.version, r.reference FROM reservations r JOIN members m ON m.id = $1
        WHERE r.restaurant_id = $2 AND r.reserved_on = $3::date AND r.status = 'confirmed'
          AND (r.phone_e164 = m.phone_e164 OR lower(r.email) = m.email)
        ORDER BY r.reserved_at`,
      [memberId, restaurantId, serviceDay(now)],
    );
    // The first whose window is open: "Đã đến" starts an hour before the sitting.
    for (const r of rows) {
      const to = { id: r.id, version: r.version, to: 'seated' as const, reason: null, notifyGuest: false };
      const moved = await transitionReservation(pool, { id: actor.id, label: actor.name ?? actor.email }, to, { now });
      if (moved.ok) return r.reference;
    }
  } catch (err) {
    console.error('member_seat_failed', { name: err instanceof Error ? err.name : typeof err });
  }
  return null;
}

/** A mistaken scan, the same day. A gift it brought goes too, unless it has been used or is still earned. The booking stays as it is. */
export async function cancelCheckIn(pool: Pool, actor: AuditActor, checkInId: string, now = new Date()): Promise<{ ok: true; data: null } | { ok: false; code: 'not_found' }> {
  const day = serviceDay(now);
  return withTransaction(pool, async (client) => {
    const owner = await client.query<{ id: string }>('SELECT member_id::text AS id FROM member_check_ins WHERE id = $1', [checkInId]);
    const memberId = owner.rows[0] && (await lockMember(client, 'id', owner.rows[0].id));
    if (!memberId) return { ok: false as const, code: 'not_found' as const };
    const { rows } = await client.query<{ at: Date; restaurant_id: string }>(
      `UPDATE member_check_ins SET cancelled_at = now(), cancelled_by = $2
        WHERE id = $1 AND cancelled_at IS NULL AND service_day = $3::date RETURNING at, restaurant_id`,
      [checkInId, actor.id, day],
    );
    if (!rows[0]) return { ok: false as const, code: 'not_found' as const };
    const visits = await countVisits(client, memberId, day);
    const lost = (await listTiers(client)).filter((t) => visits < giftAt(t)).map((t) => t.id);
    await client.query(`DELETE FROM member_rewards WHERE member_id = $1 AND redeemed_at IS NULL AND tier_id = ANY ($2::text[]) AND (issued_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date >= $3::date`, [
      memberId,
      lost,
      day,
    ]);
    await insertAudit(client, actor, { action: 'member.check_in_cancel', entityType: 'member', entityId: memberId, before: { restaurant: rows[0].restaurant_id, day } });
    return { ok: true as const, data: null };
  });
}

/** A gift is used once: the second tap, or a second desk, gets not_found. */
export async function redeemReward(pool: Pool, actor: AuditActor, rewardId: string): Promise<{ ok: true; data: null } | { ok: false; code: 'not_found' }> {
  return withTransaction(pool, async (client) => {
    const { rows } = await client.query<{ member_id: string; tier_id: string }>(
      `UPDATE member_rewards SET redeemed_at = now(), redeemed_by = $2, redeemed_name = $3
        WHERE id = $1 AND redeemed_at IS NULL AND expires_at > now() RETURNING member_id::text, tier_id`,
      [rewardId, actor.id, actor.name ?? actor.email],
    );
    if (!rows[0]) return { ok: false as const, code: 'not_found' as const };
    await insertAudit(client, actor, { action: 'member.gift', entityType: 'member', entityId: rows[0].member_id, after: { tier: rows[0].tier_id } });
    return { ok: true as const, data: null };
  });
}

export type DeskVisit = { id: string; memberCode: string; memberName: string; restaurantName: string; at: string; staffName: string };
export type DeskBooking = { reference: string; time: string; name: string; guests: number; restaurantName: string; status: 'confirmed' | 'seated' };

/** What the desk sees of today: the check-ins (one may be taken back) and the tables booked at the restaurants that take part. */
export async function loadDesk(db: Db, now = new Date()): Promise<{ restaurants: { id: string; name: string }[]; visits: DeskVisit[]; bookings: DeskBooking[] }> {
  const day = [serviceDay(now)];
  const restaurants = await db.query<{ id: string; name: string }>(
    'SELECT r.id, r.name FROM member_restaurants p JOIN restaurants r ON r.id = p.restaurant_id ORDER BY r.sort_order, r.name',
  );
  const visits = await db.query<DeskVisit>(
    `SELECT c.id::text, m.code AS "memberCode", m.name AS "memberName", r.name AS "restaurantName",
            to_char(c.at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'HH24:MI') AS at, c.staff_name AS "staffName"
       FROM member_check_ins c JOIN members m ON m.id = c.member_id JOIN restaurants r ON r.id = c.restaurant_id
      WHERE c.service_day = $1::date AND c.cancelled_at IS NULL ORDER BY c.at DESC`,
    day,
  );
  const bookings = await db.query<DeskBooking>(
    `SELECT v.reference, v.reserved_at AS time, v.guest_name AS name, v.guests, r.name AS "restaurantName", v.status
       FROM reservations v JOIN member_restaurants p USING (restaurant_id) JOIN restaurants r ON r.id = v.restaurant_id
      WHERE v.reserved_on = $1::date AND v.status IN ('confirmed', 'seated') AND NOT v.is_test ORDER BY v.reserved_at, r.name`,
    day,
  );
  return { restaurants: restaurants.rows, visits: visits.rows, bookings: bookings.rows };
}
