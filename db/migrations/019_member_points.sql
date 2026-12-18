-- Furama Points (2026-12): the front desk types in the bill when it scans a card, and the bill earns points,
-- usable at once. Editors and Admins take a bill's points back within 7 days, with a reason. Tiers still count
-- visits; a tier only multiplies the points. Adds only, in one transaction, safe to re-run.

-- 1. How much eligible spending makes one point (Finance's figure; 10,000 VND to begin with), and each tier's
--    multiplier on it (1.00 until Finance says otherwise).
ALTER TABLE member_settings ADD COLUMN IF NOT EXISTS vnd_per_point integer NOT NULL DEFAULT 10000
  CHECK (vnd_per_point BETWEEN 1000 AND 1000000);
ALTER TABLE member_tiers ADD COLUMN IF NOT EXISTS point_rate numeric(3, 2) NOT NULL DEFAULT 1.00
  CHECK (point_rate BETWEEN 1 AND 3);

-- 2. One row per bill. A bill number belongs to one card at a time (per restaurant: iPos numbers each outlet's
--    bills); one taken back may be typed in again, for the right card. Points last 12 months from the bill.
CREATE TABLE IF NOT EXISTS member_points (
  id            bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  member_id     bigint      NOT NULL REFERENCES members (id) ON DELETE CASCADE,
  restaurant_id text        NOT NULL REFERENCES restaurants (id),
  bill_no       text        NOT NULL CHECK (bill_no ~ '^[0-9A-Za-z./_-]{1,40}$'),
  bill_vnd      bigint      NOT NULL CHECK (bill_vnd BETWEEN 1 AND 1000000000),
  points        integer     NOT NULL CHECK (points >= 0),
  at            timestamptz NOT NULL DEFAULT now(),
  expires_at    timestamptz NOT NULL,
  -- Snapshots, as in member_check_ins: they outlive a removed staff account.
  staff_id      text        NOT NULL,
  staff_name    text        NOT NULL,
  revoked_at    timestamptz,
  revoked_by    text,
  revoked_name  text,
  revoke_reason text        CHECK (length(revoke_reason) BETWEEN 1 AND 200),
  CHECK ((revoked_at IS NULL) = (revoke_reason IS NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS member_points_bill_idx ON member_points (restaurant_id, bill_no) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS member_points_member_idx ON member_points (member_id, at DESC);
CREATE INDEX IF NOT EXISTS member_points_at_idx ON member_points (at);
