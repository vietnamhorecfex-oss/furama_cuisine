import { readFileSync } from 'node:fs';
import pg from 'pg';
import { beforeAll, describe, expect, it } from 'vitest';
import pack from '@/db/translation-packs/2026-12-outlets-vietnamese.json';
import { LIMITS } from '@/lib/admin/content-rules';
import { getRestaurantEditor, restaurantValues, saveRestaurantContent } from '@/lib/server/content-admin/restaurants';
import { TEST_DATABASE_URL, databaseUrl, migrate, resetDatabase, withClient } from '../helpers/db';

/*
 * Migration 016: the outlets outside the resort. It only adds, never switches
 * online booking on, and the shipped Vietnamese pack translates exactly the
 * English it writes (pack-fallback.ts matches by that text).
 */

const url = databaseUrl('furama_cuisine_migrate016_test');
const FILE = 'db/migrations/016_outlets.sql';
const sql = (text: string, values: unknown[] = []) => withClient(url, (c) => c.query(text, values));
const ids = async (table: string) => (await sql(`SELECT id::text FROM ${table} ORDER BY id`)).rows.map((r) => r.id as string);

describe.skipIf(!TEST_DATABASE_URL)('migration 016: the outlets (database)', () => {
  let before: { restaurants: string; destinations: string[] };
  const catalogue = async () => JSON.stringify((await sql(`SELECT * FROM restaurants WHERE sort_order < 20 ORDER BY id`)).rows);

  beforeAll(async () => {
    resetDatabase(url, '015_legal_brand_name.sql');
    before = { restaurants: await catalogue(), destinations: await ids('destinations') };
    migrate(url, '016_outlets.sql');
  });

  it('leaves what was there, adds 16 restaurants and 2 destinations, and takes no booking for them', async () => {
    expect(await catalogue()).toBe(before.restaurants);
    expect((await ids('destinations')).filter((d) => !before.destinations.includes(d))).toEqual(['riverside', 'saigon']);
    const { rows } = await sql(`SELECT booking_enabled, count(*)::int AS n FROM restaurants WHERE sort_order >= 20 GROUP BY 1`);
    expect(rows).toEqual([{ booking_enabled: false, n: 16 }]);
    const open = await sql(`SELECT p.id FROM service_periods p JOIN restaurants r ON r.id = p.restaurant_id WHERE r.sort_order >= 20 AND p.covers_per_slot > 0`);
    expect(open.rows).toEqual([]);
  });

  it('writes the English the Vietnamese pack names, for every item', async () => {
    const tables = { restaurants: 'restaurant_i18n:restaurant_id', destinations: 'destination_i18n:destination_id' };
    for (const item of pack.items) {
      const [table, key] = tables[item.entity as keyof typeof tables].split(':');
      const { rows } = await sql(`SELECT * FROM ${table} WHERE ${key}::text = $1 AND locale = 'en'`, [item.id]);
      expect(rows[0], item.id).toMatchObject(item.en);
    }
    expect(pack.items).toHaveLength(18);
  });

  it('writes nothing the admin would refuse: staff can save each of them as it is', async () => {
    const pool = new pg.Pool({ connectionString: url });
    try {
      for (const { entity, id } of pack.items) {
        if (entity !== 'restaurants') continue;
        const { snapshot, token } = (await getRestaurantEditor(pool, id))!;
        const saved = await saveRestaurantContent(pool, { id: 'staff-lan', email: 'lan@furama.test', name: 'Lan' }, id, token, restaurantValues(snapshot));
        expect(saved, id).toMatchObject({ ok: true });
      }
      expect(LIMITS.destinations.max).toBeGreaterThanOrEqual((await sql(`SELECT id FROM destinations WHERE is_published`)).rows.length);
    } finally {
      await pool.end();
    }
  });

  it('re-runs without adding a row, and the runbook post-check passes', async () => {
    const count = async () =>
      (
        await sql(`SELECT (SELECT count(*) FROM media) AS m, (SELECT count(*) FROM restaurants) AS r, (SELECT count(*) FROM service_periods) AS p,
                          (SELECT count(*) FROM restaurant_cuisines) AS c, (SELECT count(*) FROM destinations) AS d`)
      ).rows[0];
    const once = await count();
    await sql(readFileSync(FILE, 'utf8'));
    expect(await count()).toEqual(once);
    expect((await sql(readFileSync('db/checks/postcheck-016.sql', 'utf8'))).rows.filter((r) => !r.ok)).toEqual([]);
  });
});
