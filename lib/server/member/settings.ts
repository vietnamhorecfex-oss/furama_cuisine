import 'server-only';
import type { Pool, PoolClient } from 'pg';
import type { Db } from '@/db/client';
import { insertAudit, withTransaction, type AuditActor } from '@/lib/server/audit';
import { conflictBy, US, type Conflict } from '@/lib/server/conflict';

/*
 * The programme's settings: the switch, the points' rate, the tiers with their gifts and multipliers, and the
 * restaurants that take part. One screen (/admin/settings/members), one
 * token: member_settings.updated_at.
 */

export type MemberTier = {
  id: string;
  name: string;
  minVisits: number;
  giftVi: string | null;
  giftEn: string | null;
  /** How long a guest has to use the gift. */
  giftDays: number;
  /** The tier's multiplier on a bill's points (1.00–3.00). */
  pointRate: number;
};
export type MemberSettings = { enabled: boolean; token: string; vndPerPoint: number; tiers: MemberTier[]; restaurantIds: string[] };

export async function listTiers(db: Db): Promise<MemberTier[]> {
  const { rows } = await db.query<MemberTier>(
    `SELECT id, name, min_visits AS "minVisits", gift_vi AS "giftVi", gift_en AS "giftEn", gift_days AS "giftDays",
            point_rate::float8 AS "pointRate"
       FROM member_tiers ORDER BY position`,
  );
  return rows;
}

export async function membersEnabled(db: Db): Promise<boolean> {
  const { rows } = await db.query<{ enabled: boolean }>('SELECT enabled FROM member_settings');
  return rows[0]?.enabled ?? false;
}

/** The tiers while the programme is on, or null: what a guest without a card may see. */
export async function openTiers(db: Db): Promise<MemberTier[] | null> {
  return (await membersEnabled(db)) ? listTiers(db) : null;
}

export async function getMemberSettings(db: Db): Promise<MemberSettings> {
  const { rows } = await db.query<{ enabled: boolean; token: string; vndPerPoint: number }>(
    `SELECT enabled, ${US('updated_at')} AS token, vnd_per_point AS "vndPerPoint" FROM member_settings`,
  );
  const taking = await db.query<{ id: string }>('SELECT restaurant_id AS id FROM member_restaurants ORDER BY 1');
  return { ...rows[0], tiers: await listTiers(db), restaurantIds: taking.rows.map((r) => r.id) };
}

export type MemberSettingsInput = Omit<MemberSettings, 'tiers'> & { tiers: MemberTier[] };

/** The tiers given must be the ones there are: they are edited here, never added or removed. */
export async function saveMemberSettings(
  pool: Pool,
  actor: AuditActor,
  input: MemberSettingsInput,
): Promise<{ ok: true; data: null } | Conflict | { ok: false; code: 'not_found' }> {
  return withTransaction(pool, async (client: PoolClient) => {
    const { rows } = await client.query<{ token: string; updated_at: Date; updated_by: string | null }>(
      `SELECT ${US('updated_at')} AS token, updated_at, updated_by FROM member_settings FOR UPDATE`,
    );
    if (rows[0].token !== input.token) return conflictBy(client, rows[0].updated_by, rows[0].updated_at);
    const { token: _before, ...before } = await getMemberSettings(client);
    const known = new Set(before.tiers.map((t) => t.id));
    if (input.tiers.length !== known.size || input.tiers.some((t) => !known.has(t.id))) return { ok: false as const, code: 'not_found' as const };

    await client.query('UPDATE member_settings SET enabled = $1, vnd_per_point = $3, updated_at = now(), updated_by = $2', [input.enabled, actor.id, input.vndPerPoint]);
    for (const t of input.tiers) {
      await client.query('UPDATE member_tiers SET name = $2, min_visits = $3, gift_vi = $4, gift_en = $5, gift_days = $6, point_rate = $7 WHERE id = $1', [
        t.id,
        t.name,
        t.minVisits,
        t.giftVi,
        t.giftEn,
        t.giftDays,
        t.pointRate,
      ]);
    }
    await client.query('DELETE FROM member_restaurants');
    await client.query('INSERT INTO member_restaurants (restaurant_id) SELECT id FROM restaurants WHERE id = ANY ($1::text[])', [input.restaurantIds]);
    const { token: _after, ...after } = await getMemberSettings(client);
    await insertAudit(client, actor, { action: 'settings', entityType: 'member_settings', entityId: null, before, after });
    return { ok: true as const, data: null };
  });
}
