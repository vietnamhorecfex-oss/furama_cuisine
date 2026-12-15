import 'server-only';
import { getPool, type Db } from '@/db/client';

/**
 * A fixed-window counter per key, for the public JSON routes that have no
 * browser to run BotID in (the mobile app's POST /api/reservations). It keeps
 * its rows in auth_rate_limit, the table Better Auth stores its per-IP limits
 * in (migration 005): our keys end in an /api/… path, Better Auth's in an auth
 * one, so they never meet. One atomic upsert, so every server instance counts
 * the same window; last_request holds the window's start here (epoch ms).
 * shortcut: rows are never swept (one per address and route), add a cron delete when the table grows.
 */
export async function overLimit(key: string, max: number, windowMs: number, now = Date.now(), db: Db = getPool()): Promise<boolean> {
  const { rows } = await db.query<{ count: number }>(
    `INSERT INTO auth_rate_limit (id, key, count, last_request) VALUES ($1, $1, 1, $2::bigint)
     ON CONFLICT (key) DO UPDATE SET
       count = CASE WHEN auth_rate_limit.last_request <= $2::bigint - $3::bigint THEN 1 ELSE auth_rate_limit.count + 1 END,
       last_request = CASE WHEN auth_rate_limit.last_request <= $2::bigint - $3::bigint THEN $2::bigint ELSE auth_rate_limit.last_request END
     RETURNING count`,
    [key, now, windowMs],
  );
  return rows[0].count > max;
}
