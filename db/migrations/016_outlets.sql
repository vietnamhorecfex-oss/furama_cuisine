-- Furama's outlets outside the resort (2026-12). Adds only, one transaction, safe to re-run.
--
-- 16 restaurants that carry the same names as Furama's own: the resort's
-- beachfront steakhouse and two more at MM Supercenter, Thai Siam Kitchen at
-- Indochina Riverside, and 12 sister restaurants in Ho Chi Minh City, run by
-- Menas Group. Two new destinations hold the last two groups. Addresses,
-- phones and hours are what the restaurants publish (README, "Migration 016",
-- names the pages); what none of them states is left out (NULL, or no service
-- period). Photographs are the restaurants' own, measured from the files; two
-- cards were already waiting in the library since 013.
--
-- None takes online booking: a request would reach the resort's reservations
-- desk, which does not run these dining rooms. covers_per_slot is 0 until
-- staff set a capacity, so switching booking on alone opens no table.
-- Vietnamese: db/translation-packs/2026-12-outlets-vietnamese.json.

INSERT INTO media (storage, url, pathname, content_type, width, height, bytes, is_decorative)
SELECT 'static', v.pathname, v.pathname, 'image/jpeg', v.width, v.height, v.bytes, v.is_decorative
  FROM (VALUES
    ('/assets/dest-indochina-riverside.jpg', 700, 1091, 146309, true),
    ('/assets/dest-ho-chi-minh-city.jpg', 700, 1091, 196273, true),
    ('/assets/r-thai-siam-kitchen-mm.jpg', 1280, 960, 204349, false),
    ('/assets/r-thai-siam-kitchen-riverside.jpg', 1280, 960, 233012, false),
    ('/assets/r-steakhouse-the-fan-kim-long.jpg', 1280, 960, 173472, false),
    ('/assets/r-thai-siam-kitchen-huynh-tan-phat.jpg', 1280, 960, 190004, false),
    ('/assets/r-thai-siam-kitchen-nguyen-thi-thap.jpg', 1280, 960, 183934, false),
    ('/assets/r-thai-siam-kitchen-vo-van-ngan.jpg', 1280, 960, 215192, false),
    ('/assets/r-don-ciprianis-celesta-rise.jpg', 1280, 960, 233777, false),
    ('/assets/r-don-ciprianis-nguyen-thi-thap.jpg', 1280, 960, 279966, false),
    ('/assets/r-don-ciprianis-vo-van-ngan.jpg', 1280, 960, 236115, false),
    ('/assets/r-hura-izakaya-nguyen-thi-thap.jpg', 1280, 960, 276587, false),
    ('/assets/r-v-senses-dining-celesta-rise.jpg', 1280, 960, 245593, false),
    ('/assets/r-v-senses-dining-menas-mall.jpg', 1280, 960, 299553, false),
    ('/assets/r-lamuse-gourmet-cafe-tran-nao.jpg', 1280, 960, 236374, false),
    ('/assets/r-yum-food-village-galaxy.jpg', 1280, 960, 269739, false)
  ) AS v(pathname, width, height, bytes, is_decorative)
ON CONFLICT (pathname) DO NOTHING;

INSERT INTO media_i18n (media_id, locale, alt, origin)
SELECT m.id, 'en', v.alt, 'seed'
  FROM (VALUES
    ('/assets/r-thai-siam-kitchen-mm.jpg', 'Thai Siam Kitchen · MM Supercenter'),
    ('/assets/r-thai-siam-kitchen-riverside.jpg', 'Thai Siam Kitchen · Indochina Riverside'),
    ('/assets/r-steakhouse-the-fan-kim-long.jpg', 'Steakhouse The Fan · Kim Long Villas'),
    ('/assets/r-thai-siam-kitchen-huynh-tan-phat.jpg', 'Thai Siam Kitchen · Huỳnh Tấn Phát'),
    ('/assets/r-thai-siam-kitchen-nguyen-thi-thap.jpg', 'Thai Siam Kitchen · Nguyễn Thị Thập'),
    ('/assets/r-thai-siam-kitchen-vo-van-ngan.jpg', 'Thai Siam Kitchen · Võ Văn Ngân'),
    ('/assets/r-don-ciprianis-celesta-rise.jpg', 'Don Cipriani’s · Celesta Rise'),
    ('/assets/r-don-ciprianis-nguyen-thi-thap.jpg', 'Don Cipriani’s · Nguyễn Thị Thập'),
    ('/assets/r-don-ciprianis-vo-van-ngan.jpg', 'Don Cipriani’s · Võ Văn Ngân'),
    ('/assets/r-hura-izakaya-nguyen-thi-thap.jpg', 'Hura Izakaya · Nguyễn Thị Thập'),
    ('/assets/r-v-senses-dining-celesta-rise.jpg', 'V-Senses Dining · Celesta Rise'),
    ('/assets/r-v-senses-dining-menas-mall.jpg', 'V-Senses Dining · Menas Mall'),
    ('/assets/r-lamuse-gourmet-cafe-tran-nao.jpg', 'L’Amuse Gourmet Café · Trần Não'),
    ('/assets/r-yum-food-village-galaxy.jpg', 'Yum Food Village · Galaxy Innovation Hub')
  ) AS v(pathname, alt)
  JOIN media m ON m.pathname = v.pathname
ON CONFLICT DO NOTHING;

-- Between MM Supercenter (30) and the "Future Locations" teaser (40).
INSERT INTO destinations (id, kind, card_image_id, map_url, sort_order)
SELECT v.id, 'venue', m.id, v.map_url, v.sort_order
  FROM (VALUES
    ('riverside', 32, '/assets/dest-indochina-riverside.jpg', 'https://maps.app.goo.gl/YjoxttZjmY5CxSHT9'),
    ('saigon', 35, '/assets/dest-ho-chi-minh-city.jpg', NULL)
  ) AS v(id, sort_order, pathname, map_url)
  JOIN media m ON m.pathname = v.pathname
ON CONFLICT DO NOTHING;

INSERT INTO destination_i18n (destination_id, locale, name, card_title_1, card_title_2, card_blurb_1, card_blurb_2, address, origin)
SELECT v.id, 'en', v.name, v.t1, v.t2, v.b1, v.b2, v.address, 'seed'
  FROM (VALUES
    ('riverside', 'Indochina Riverside', 'Indochina', 'Riverside', 'Thai flavours', 'by the Hàn River', '74 Bạch Đằng, Hải Châu, Đà Nẵng'),
    ('saigon', 'Ho Chi Minh City', 'Ho Chi Minh', 'City', 'Sister restaurants', 'in the south', NULL)
  ) AS v(id, name, t1, t2, b1, b2, address)
ON CONFLICT DO NOTHING;

INSERT INTO restaurants (id, slug, name, destination_id, card_image_id, detail_image_id, phone_e164, phone_display, map_url,
                         has_detail_page, booking_enabled, sort_order)
SELECT v.id, v.id, v.name, v.destination_id, m.id, m.id, v.phone_e164, v.phone_display, v.map_url, true, false, v.sort_order
  FROM (VALUES
    ('steak-house-the-fan-resort', 'Steak House The Fan', 'resort', '/assets/r-steak-house-the-fan-resort.jpg', NULL, NULL, NULL, 20),
    ('steakhouse-the-fan-mm', 'Steakhouse The Fan · MM Supercenter', 'mm', '/assets/r-the-fan-mm.jpg', '+84813598989', '0813 598 989', 'https://maps.google.com/?q=Steakhouse+The+Fan+MM+Supercenter+%C4%90%C3%A0+N%E1%BA%B5ng%2C+167+Nguy%E1%BB%85n+Sinh+S%E1%BA%AFc', 21),
    ('thai-siam-kitchen-mm', 'Thai Siam Kitchen · MM Supercenter', 'mm', '/assets/r-thai-siam-kitchen-mm.jpg', '+84889868898', '0889 86 88 98', 'https://maps.app.goo.gl/dLfmqTekcD7rPHTC8', 22),
    ('thai-siam-kitchen-riverside', 'Thai Siam Kitchen · Indochina Riverside', 'riverside', '/assets/r-thai-siam-kitchen-riverside.jpg', '+84856868898', '0856 86 88 98', 'https://maps.app.goo.gl/YjoxttZjmY5CxSHT9', 23),
    ('steakhouse-the-fan-kim-long', 'Steakhouse The Fan · Kim Long Villas', 'saigon', '/assets/r-steakhouse-the-fan-kim-long.jpg', '+84833555759', '0833 55 57 59', 'https://maps.google.com/?q=Steakhouse+The+Fan+Kim+Long+Villas%2C+KL53-55+Nguy%E1%BB%85n+H%E1%BB%AFu+Th%E1%BB%8D%2C+Nh%C3%A0+B%C3%A8%2C+H%E1%BB%93+Ch%C3%AD+Minh', 24),
    ('thai-siam-kitchen-huynh-tan-phat', 'Thai Siam Kitchen · Huỳnh Tấn Phát', 'saigon', '/assets/r-thai-siam-kitchen-huynh-tan-phat.jpg', '+84825868898', '0825 86 88 98', 'https://maps.app.goo.gl/MfG3vf8NcepScdMZA', 25),
    ('thai-siam-kitchen-nguyen-thi-thap', 'Thai Siam Kitchen · Nguyễn Thị Thập', 'saigon', '/assets/r-thai-siam-kitchen-nguyen-thi-thap.jpg', '+84823868898', '0823 868 898', 'https://maps.app.goo.gl/bRaXMpLrhxrJbBs46', 26),
    ('thai-siam-kitchen-vo-van-ngan', 'Thai Siam Kitchen · Võ Văn Ngân', 'saigon', '/assets/r-thai-siam-kitchen-vo-van-ngan.jpg', '+84826868898', '0826 86 88 98', 'https://maps.app.goo.gl/AwerWcTCrrVGcfWM9', 27),
    ('don-ciprianis-celesta-rise', 'Don Cipriani’s · Celesta Rise', 'saigon', '/assets/r-don-ciprianis-celesta-rise.jpg', '+84889768899', '0889 76 88 99', 'https://maps.google.com/?q=Don+Cipriani%27s+Italian+Restaurant%2C+Celesta+Rise%2C+Nguy%E1%BB%85n+H%E1%BB%AFu+Th%E1%BB%8D%2C+Nh%C3%A0+B%C3%A8%2C+H%E1%BB%93+Ch%C3%AD+Minh', 28),
    ('don-ciprianis-nguyen-thi-thap', 'Don Cipriani’s · Nguyễn Thị Thập', 'saigon', '/assets/r-don-ciprianis-nguyen-thi-thap.jpg', '+84823868898', '0823 868 898', 'https://maps.google.com/?q=Don+Cipriani%27s%2C+313+Nguy%E1%BB%85n+Th%E1%BB%8B+Th%E1%BA%ADp%2C+H%E1%BB%93+Ch%C3%AD+Minh', 29),
    ('don-ciprianis-vo-van-ngan', 'Don Cipriani’s · Võ Văn Ngân', 'saigon', '/assets/r-don-ciprianis-vo-van-ngan.jpg', NULL, NULL, 'https://maps.google.com/?q=Don+Cipriani%27s%2C+Mena+Town%2C+188+V%C3%B5+V%C4%83n+Ng%C3%A2n%2C+Th%E1%BB%A7+%C4%90%E1%BB%A9c%2C+H%E1%BB%93+Ch%C3%AD+Minh', 30),
    ('hura-izakaya-nguyen-thi-thap', 'Hura Izakaya · Nguyễn Thị Thập', 'saigon', '/assets/r-hura-izakaya-nguyen-thi-thap.jpg', NULL, NULL, 'https://maps.google.com/?q=Hura+Izakaya%2C+313+Nguy%E1%BB%85n+Th%E1%BB%8B+Th%E1%BA%ADp%2C+H%E1%BB%93+Ch%C3%AD+Minh', 31),
    ('v-senses-dining-celesta-rise', 'V-Senses Dining · Celesta Rise', 'saigon', '/assets/r-v-senses-dining-celesta-rise.jpg', '+84889768899', '0889 76 88 99', 'https://maps.google.com/?q=V-Senses+Dining%2C+Celesta+Rise%2C+Nguy%E1%BB%85n+H%E1%BB%AFu+Th%E1%BB%8D%2C+Nh%C3%A0+B%C3%A8%2C+H%E1%BB%93+Ch%C3%AD+Minh', 32),
    ('v-senses-dining-menas-mall', 'V-Senses Dining · Menas Mall', 'saigon', '/assets/r-v-senses-dining-menas-mall.jpg', '+84858198989', '085 819 8989', 'https://maps.google.com/?q=V-Senses+Dining%2C+Menas+Mall+Saigon+Airport%2C+60A+Tr%C6%B0%E1%BB%9Dng+S%C6%A1n%2C+H%E1%BB%93+Ch%C3%AD+Minh', 33),
    ('lamuse-gourmet-cafe-tran-nao', 'L’Amuse Gourmet Café · Trần Não', 'saigon', '/assets/r-lamuse-gourmet-cafe-tran-nao.jpg', NULL, NULL, 'https://maps.google.com/?q=L%27Amuse+Gourmet+Cafe%2C+165+Tr%E1%BA%A7n+N%C3%A3o%2C+An+Kh%C3%A1nh%2C+H%E1%BB%93+Ch%C3%AD+Minh', 34),
    ('yum-food-village-galaxy', 'Yum Food Village · Galaxy Innovation Hub', 'saigon', '/assets/r-yum-food-village-galaxy.jpg', NULL, NULL, 'https://maps.google.com/?q=Yum+Food+Village%2C+Galaxy+Innovation+Hub%2C+D1%2C+T%C4%83ng+Nh%C6%A1n+Ph%C3%BA%2C+H%E1%BB%93+Ch%C3%AD+Minh', 35)
  ) AS v(id, name, destination_id, pathname, phone_e164, phone_display, map_url, sort_order)
  JOIN media m ON m.pathname = v.pathname
ON CONFLICT DO NOTHING;

INSERT INTO restaurant_i18n (restaurant_id, locale, type_label, detail_kicker, story, origin)
SELECT v.id, 'en', v.type_label, v.detail_kicker, v.story, 'seed'
  FROM (VALUES
    ('steak-house-the-fan-resort', 'Steak & Wine · Beachfront', 'Furama Resort Danang · 103–105 Võ Nguyên Giáp, Ngũ Hành Sơn',
     'The resort’s beachfront steakhouse, and the first of The Fan’s restaurants, where fine food meets art. Prime cuts from the grill, seafood and a wine list, by the sea at Furama Resort Danang. Open for dinner, 18:00–22:00.'),
    ('steakhouse-the-fan-mm', 'Steak & Grill · Ground Floor', 'Ground floor food court, MM Supercenter · 167 Nguyễn Sinh Sắc, Đà Nẵng',
     'The Fan’s everyday steakhouse, in the ground-floor food court of MM Supercenter Đà Nẵng. Steaks from the grill for a family lunch, a break from shopping or a company party. Open daily 9:00–22:00.'),
    ('thai-siam-kitchen-mm', 'Thai · 3F', 'Floor 3, MM Supercenter · 167 Nguyễn Sinh Sắc, Đà Nẵng',
     'Thai cooking on the third floor of MM Supercenter Đà Nẵng, around an open show kitchen. Open Monday to Friday 10:30–14:00 and 17:00–22:00, and all day 10:00–22:00 on Saturday and Sunday.'),
    ('thai-siam-kitchen-riverside', 'Thai · 2F', 'Floor 2, Indochina Riverside · 74 Bạch Đằng, Hải Châu, Đà Nẵng',
     'Thai Siam Kitchen in the city centre, on the second floor of Indochina Riverside, by the Hàn River. Open Monday to Friday 10:30–14:00 and 17:00–21:30, and all day 10:30–22:00 at the weekend.'),
    ('steakhouse-the-fan-kim-long', 'Steak, Wine & Teppanyaki', 'Kim Long Villas, KL53–55 Nguyễn Hữu Thọ, Ho Chi Minh City',
     'A villa of deep red walls, paintings and a long marble bar, with a teppanyaki counter where the chefs cook in front of you. Named a Must-Visit Aesthetic Dining Experience at the Flavors Awards 2024. Open daily 10:00–23:00.'),
    ('thai-siam-kitchen-huynh-tan-phat', 'Thai Restaurant', '547 Huỳnh Tấn Phát, Tân Thuận, Ho Chi Minh City',
     'Thai Siam Kitchen’s first address in Ho Chi Minh City, opened in March 2026: room for up to 100 guests, green banquettes and a shelf of Thai spices above the open kitchen. Open daily 10:00–14:00 and 17:00–22:00.'),
    ('thai-siam-kitchen-nguyen-thi-thap', 'Thai Restaurant', 'Mena Gourmet, 313 Nguyễn Thị Thập, Tân Mỹ, Ho Chi Minh City',
     'Thai cooking at Mena Gourmet on Nguyễn Thị Thập, between earthen walls and jade-green lamps. Open daily 10:00–14:00 and 17:00–22:00.'),
    ('thai-siam-kitchen-vo-van-ngan', 'Thai · 2F', 'Floor 2, Mena Town, 188 Võ Văn Ngân, Thủ Đức, Ho Chi Minh City',
     'A bright room of about 200 seats on the second floor of Mena Town Thủ Đức, opened in May 2026 beside Don Cipriani’s. Open daily 10:00–14:00 and 17:00–22:00.'),
    ('don-ciprianis-celesta-rise', 'Italian Restaurant', 'Celesta Rise, Nguyễn Hữu Thọ, Nhà Bè, Ho Chi Minh City',
     'The Italian table of Furama Resort Danang, in the south of Ho Chi Minh City: painted walls, a dark wood bar and a room lined with Italian wine. Open daily 10:00–22:00.'),
    ('don-ciprianis-nguyen-thi-thap', 'Italian Restaurant · 2F', 'Floor 2, 313 Nguyễn Thị Thập, Tân Mỹ, Ho Chi Minh City',
     'An Italian courtyard brought indoors: an olive tree, wisteria, navy awnings and patterned tiles, on the second floor of 313 Nguyễn Thị Thập. Open daily 10:00–22:00.'),
    ('don-ciprianis-vo-van-ngan', 'Italian Restaurant · 2F', 'Floor 2, Mena Town, 188 Võ Văn Ngân, Thủ Đức, Ho Chi Minh City',
     'Brick arches, chandeliers and a terracotta chequerboard floor for about 180 guests, with an Italian executive chef in the kitchen. On the second floor of Mena Town Thủ Đức.'),
    ('hura-izakaya-nguyen-thi-thap', 'Japanese Izakaya · 2F', 'Floor 2, 313 Nguyễn Thị Thập, Tân Mỹ, Ho Chi Minh City',
     'Hura’s second izakaya, after the one at Furama Dining House: a Japanese coastal tavern with irori grilling over a sand hearth, yakiniku and sake bombs under a cherry tree and paper lanterns.'),
    ('v-senses-dining-celesta-rise', 'Vietnamese Restaurant', 'Ground floor, Celesta Rise, Nguyễn Hữu Thọ, Nhà Bè, Ho Chi Minh City',
     'Vietnamese cooking in a room of warm brick, dark wood and painted silk, on the ground floor of Celesta Rise.'),
    ('v-senses-dining-menas-mall', 'Vietnamese Restaurant · 5F', 'Floor 5, Menas Mall Saigon Airport, 60A Trường Sơn, Ho Chi Minh City',
     'Vietnamese family meals on the fifth floor of Menas Mall, close to Tân Sơn Nhất airport. Open daily 9:30–22:00.'),
    ('lamuse-gourmet-cafe-tran-nao', 'Coffee & Pastries', 'Mena Gourmet Market, 165 Trần Não, An Khánh, Ho Chi Minh City',
     'Coffee and pastries at a teal counter crowned with flowers, inside Mena Gourmet Market on Trần Não.'),
    ('yum-food-village-galaxy', 'Multi-cuisine Food Court · Level 3A', 'Level 3A, Galaxy Innovation Hub, D1, Tăng Nhơn Phú, Ho Chi Minh City',
     'A village of kitchens under one roof, with more than 300 dishes from Vietnamese home cooking to steak, pasta and salad, at Galaxy Innovation Hub.')
  ) AS v(id, type_label, detail_kicker, story)
ON CONFLICT DO NOTHING;

INSERT INTO restaurant_cuisines (restaurant_id, cuisine_id, sort_order)
VALUES
    ('steak-house-the-fan-resort', 'steak-grill', 0),
    ('steakhouse-the-fan-mm', 'steak-grill', 0),
    ('thai-siam-kitchen-mm', 'thai', 0),
    ('thai-siam-kitchen-riverside', 'thai', 0),
    ('steakhouse-the-fan-kim-long', 'steak-grill', 0),
    ('thai-siam-kitchen-huynh-tan-phat', 'thai', 0),
    ('thai-siam-kitchen-nguyen-thi-thap', 'thai', 0),
    ('thai-siam-kitchen-vo-van-ngan', 'thai', 0),
    ('don-ciprianis-celesta-rise', 'italian', 0),
    ('don-ciprianis-nguyen-thi-thap', 'italian', 0),
    ('don-ciprianis-vo-van-ngan', 'italian', 0),
    ('hura-izakaya-nguyen-thi-thap', 'japanese', 0),
    ('v-senses-dining-celesta-rise', 'vietnamese', 0),
    ('v-senses-dining-menas-mall', 'vietnamese', 0),
    ('lamuse-gourmet-cafe-tran-nao', 'cafe-lounge', 0),
    ('yum-food-village-galaxy', 'international', 0),
    ('yum-food-village-galaxy', 'vietnamese', 1)
ON CONFLICT DO NOTHING;

-- The same seatings the other restaurants were seeded with, only where they fall inside the published hours.
INSERT INTO service_periods (restaurant_id, meal, first_seating, last_seating, interval_min, covers_per_slot, sort_order)
SELECT v.id, v.meal, v.first_seating, v.last_seating, v.interval_min, 0, v.sort_order
  FROM (VALUES
    ('steak-house-the-fan-resort', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('steakhouse-the-fan-mm', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('steakhouse-the-fan-mm', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('thai-siam-kitchen-mm', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('thai-siam-kitchen-mm', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('thai-siam-kitchen-riverside', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('thai-siam-kitchen-riverside', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('steakhouse-the-fan-kim-long', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('steakhouse-the-fan-kim-long', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('thai-siam-kitchen-huynh-tan-phat', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('thai-siam-kitchen-huynh-tan-phat', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('thai-siam-kitchen-nguyen-thi-thap', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('thai-siam-kitchen-nguyen-thi-thap', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('thai-siam-kitchen-vo-van-ngan', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('thai-siam-kitchen-vo-van-ngan', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('don-ciprianis-celesta-rise', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('don-ciprianis-celesta-rise', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('don-ciprianis-nguyen-thi-thap', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('don-ciprianis-nguyen-thi-thap', 'Dinner', time '18:00', time '21:00', 30, 40),
    ('v-senses-dining-menas-mall', 'Lunch', time '11:30', time '13:30', 30, 20),
    ('v-senses-dining-menas-mall', 'Dinner', time '18:00', time '21:00', 30, 40)
  ) AS v(id, meal, first_seating, last_seating, interval_min, sort_order)
 WHERE NOT EXISTS (SELECT 1 FROM service_periods p WHERE p.restaurant_id = v.id);
