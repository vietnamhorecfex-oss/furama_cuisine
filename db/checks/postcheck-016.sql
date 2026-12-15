-- Read-only checks after applying 016_outlets.sql (Neon). Every row should say ok = true.
-- psql "$DATABASE_URL_UNPOOLED" -v ON_ERROR_STOP=1 -f db/checks/postcheck-016.sql

WITH added (id) AS (
  SELECT unnest(ARRAY[
    'steak-house-the-fan-resort', 'steakhouse-the-fan-mm', 'thai-siam-kitchen-mm', 'thai-siam-kitchen-riverside',
    'steakhouse-the-fan-kim-long', 'thai-siam-kitchen-huynh-tan-phat', 'thai-siam-kitchen-nguyen-thi-thap',
    'thai-siam-kitchen-vo-van-ngan', 'don-ciprianis-celesta-rise', 'don-ciprianis-nguyen-thi-thap',
    'don-ciprianis-vo-van-ngan', 'hura-izakaya-nguyen-thi-thap', 'v-senses-dining-celesta-rise',
    'v-senses-dining-menas-mall', 'lamuse-gourmet-cafe-tran-nao', 'yum-food-village-galaxy'
  ])
)
SELECT 'migration 016 recorded' AS check,
       EXISTS (SELECT 1 FROM _migrations WHERE name = '016_outlets.sql') AS ok,
       NULL AS detail
UNION ALL
SELECT 'the 16 outlets are there, with a page and an English text',
       count(*) = 16, count(*)::text || ' of 16'
  FROM restaurants r JOIN added a USING (id)
  JOIN restaurant_i18n i ON i.restaurant_id = r.id AND i.locale = 'en' AND i.story IS NOT NULL
 WHERE r.is_published AND r.has_detail_page
UNION ALL
SELECT 'none of them takes online booking yet',
       count(*) = 0, string_agg(r.id, ', ')
  FROM restaurants r JOIN added a USING (id) WHERE r.booking_enabled
UNION ALL
SELECT 'no other restaurant has the same name',
       count(*) = 0, string_agg(r.id, ', ')
  FROM restaurants r
 WHERE r.archived_at IS NULL
   AND r.id NOT IN (SELECT id FROM added)
   AND EXISTS (SELECT 1 FROM restaurants n JOIN added a USING (id) WHERE lower(n.name) = lower(r.name))
UNION ALL
SELECT 'the two destinations are there', count(*) = 2, count(*)::text || ' of 2'
  FROM destinations d JOIN destination_i18n i ON i.destination_id = d.id AND i.locale = 'en'
 WHERE d.id IN ('riverside', 'saigon') AND d.is_published
UNION ALL
SELECT 'at most 6 destinations are shown (the home page holds no more)', count(*) <= 6, count(*)::text || ' shown'
  FROM destinations WHERE is_published;
