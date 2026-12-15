-- Furama members (2026-12): sign in with a one-time code, a QR card, check-ins
-- counted into four tiers, and a gift when a tier is reached. One transaction,
-- safe to re-run. Everything is OFF until an admin switches it on
-- (member_settings.enabled, /admin/settings/members).

-- 1. The front desk's role: it sees /admin/check-in and nothing else.
ALTER TABLE staff_user DROP CONSTRAINT IF EXISTS staff_user_role_check;
ALTER TABLE staff_user ADD CONSTRAINT staff_user_role_check CHECK (role IN ('admin', 'editor', 'reception'));
ALTER TABLE staff_invitation DROP CONSTRAINT IF EXISTS staff_invitation_role_check;
ALTER TABLE staff_invitation ADD CONSTRAINT staff_invitation_role_check CHECK (role IN ('admin', 'editor', 'reception'));

-- The log names what the desk does: member.check_in, member.check_in_cancel, member.gift, member.delete.
ALTER TABLE audit_log DROP CONSTRAINT IF EXISTS audit_log_action_check;
ALTER TABLE audit_log ADD CONSTRAINT audit_log_action_check
  CHECK (action ~ '^(create|update|delete|reorder|restore|settings|(staff|member)\.[a-z_]+)$');

-- 2. Settings: one row, the switch. Its updated_at is the whole settings screen's token.
CREATE TABLE IF NOT EXISTS member_settings (
  id          boolean     PRIMARY KEY DEFAULT true CHECK (id),
  enabled     boolean     NOT NULL DEFAULT false,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  text
);
INSERT INTO member_settings DEFAULT VALUES ON CONFLICT (id) DO NOTHING;

-- 3. The tiers. min_visits: check-ins in the last 12 months. A tier without a gift text gives none.
CREATE TABLE IF NOT EXISTS member_tiers (
  id          text        PRIMARY KEY,
  position    smallint    NOT NULL UNIQUE,
  name        text        NOT NULL CHECK (length(name) BETWEEN 1 AND 40),
  min_visits  smallint    NOT NULL CHECK (min_visits BETWEEN 0 AND 1000),
  gift_vi     text        CHECK (length(gift_vi) <= 160),
  gift_en     text        CHECK (length(gift_en) <= 160),
  gift_days   smallint    NOT NULL DEFAULT 90 CHECK (gift_days BETWEEN 1 AND 730),
  CHECK ((gift_vi IS NULL) = (gift_en IS NULL))
);
-- Sample gifts: the restaurants agree to them before the programme is switched on.
INSERT INTO member_tiers (id, position, name, min_visits, gift_vi, gift_en) VALUES
  ('hai-van',   1, 'Hải Vân',   0,  'Một ly trà tại Hải Vân Lounge',             'A cup of tea at Hải Vân Lounge'),
  ('the-fan',   2, 'The Fan',   3,  'Một ly vang tại The Fan',                   'A glass of wine at The Fan'),
  ('taya',      3, 'Tàya',      8,  'Một suất lớp nấu ăn tại Tàya House',        'A cooking class seat at Tàya House'),
  ('danaksara', 4, 'Danaksara', 20, 'Bữa tối cho hai người tại Danaksara',       'Dinner for two at Danaksara')
ON CONFLICT (id) DO NOTHING;

-- 4. Where members check in: the resort and Furama Dining House to begin with.
CREATE TABLE IF NOT EXISTS member_restaurants (
  restaurant_id text PRIMARY KEY REFERENCES restaurants (id) ON DELETE CASCADE
);
INSERT INTO member_restaurants (restaurant_id)
SELECT r.id FROM restaurants r
 WHERE r.destination_id IN ('resort', 'dining-house') AND NOT EXISTS (SELECT 1 FROM member_restaurants);

-- 5. The members. `code` is the QR card. A member signs in with the email, or (Zalo, SMS: later) a phone
-- number proved by a code; a number typed in the profile proves nothing (phone_verified false).
CREATE TABLE IF NOT EXISTS members (
  id              bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code            text        NOT NULL UNIQUE CHECK (code ~ '^[0-9A-HJKMNP-TV-Z]{12}$'),
  name            text        NOT NULL CHECK (length(name) BETWEEN 2 AND 120),
  email           text        UNIQUE CHECK (email = lower(email) AND length(email) <= 254),
  phone_e164      text        CHECK (phone_e164 ~ '^\+[0-9]{8,15}$'),
  phone_verified  boolean     NOT NULL DEFAULT false,
  locale          text        NOT NULL,
  -- The privacy policy version the guest agreed to, as on a reservation.
  consent_version text        NOT NULL,
  consent_locale  text        NOT NULL,
  consented_at    timestamptz NOT NULL DEFAULT now(),
  created_at      timestamptz NOT NULL DEFAULT now(),
  CHECK (email IS NOT NULL OR (phone_verified AND phone_e164 IS NOT NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS members_verified_phone_idx ON members (phone_e164) WHERE phone_verified;
CREATE INDEX IF NOT EXISTS members_phone_idx ON members (phone_e164);

-- 6. One live code per address or number. Only its hash is kept.
CREATE TABLE IF NOT EXISTS member_login_codes (
  channel     text        NOT NULL CHECK (channel IN ('email', 'zalo', 'sms')),
  sent_to     text        NOT NULL,
  code_hash   text        NOT NULL,
  attempts    smallint    NOT NULL DEFAULT 0,
  sent_at     timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL,
  PRIMARY KEY (channel, sent_to)
);

-- 7. A phone that is signed in. Only the token's hash is kept.
CREATE TABLE IF NOT EXISTS member_sessions (
  token_hash  text        PRIMARY KEY,
  member_id   bigint      NOT NULL REFERENCES members (id) ON DELETE CASCADE,
  created_at  timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL
);
CREATE INDEX IF NOT EXISTS member_sessions_member_idx ON member_sessions (member_id);

-- 8. Check-ins: at most one a day per restaurant (service_day: Da Nang's, the small hours count as the night before).
CREATE TABLE IF NOT EXISTS member_check_ins (
  id            bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  member_id     bigint      NOT NULL REFERENCES members (id) ON DELETE CASCADE,
  restaurant_id text        NOT NULL REFERENCES restaurants (id),
  service_day   date        NOT NULL,
  at            timestamptz NOT NULL DEFAULT now(),
  -- Snapshots, as in audit_log: they outlive a removed staff account.
  staff_id      text        NOT NULL,
  staff_name    text        NOT NULL,
  cancelled_at  timestamptz,
  cancelled_by  text
);
CREATE UNIQUE INDEX IF NOT EXISTS member_check_ins_once_idx
  ON member_check_ins (member_id, restaurant_id, service_day) WHERE cancelled_at IS NULL;
CREATE INDEX IF NOT EXISTS member_check_ins_day_idx ON member_check_ins (service_day);

-- 9. Gifts: one per tier and member, ever. The text is the one promised when it was given.
CREATE TABLE IF NOT EXISTS member_rewards (
  id            bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  member_id     bigint      NOT NULL REFERENCES members (id) ON DELETE CASCADE,
  tier_id       text        NOT NULL REFERENCES member_tiers (id),
  gift_vi       text        NOT NULL,
  gift_en       text        NOT NULL,
  issued_at     timestamptz NOT NULL DEFAULT now(),
  expires_at    timestamptz NOT NULL,
  redeemed_at   timestamptz,
  redeemed_by   text,
  redeemed_name text,
  UNIQUE (member_id, tier_id)
);
