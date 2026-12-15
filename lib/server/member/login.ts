import 'server-only';
import { createHash, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import type { Pool } from 'pg';
import type { Db } from '@/db/client';
import { withTransaction } from '@/lib/server/audit';
import { agreedPolicyVersion } from '@/lib/server/content/policy-version';
import { codeSenders, type Channel, type CodeSenders } from './channels';

/*
 * A guest signs in with a code sent to them; there is no password. Six digits
 * are safe only because a code dies after 5 wrong tries or 10 minutes, and a
 * new one is sent at most once a minute per destination (the routes add a
 * limit per address). Nothing here says whether someone is a member before
 * the right code is given. Members never touch Better Auth: staff accounts
 * are another table, another cookie, another world.
 */

export const CODE_MINUTES = 10;
const MAX_TRIES = 5;
const RESEND_SECONDS = 60;
const SESSION_DAYS = 365;

const sha256 = (text: string) => createHash('sha256').update(text).digest('hex');
const codeHash = (channel: Channel, destination: string, code: string) => sha256(`${channel}:${destination}:${code}`);

export type RequestCodeResult = { ok: true } | { ok: false; code: 'channel_unavailable' | 'wait' | 'send_failed' };

export async function requestCode(
  db: Db,
  input: { channel: Channel; destination: string; locale: string },
  { senders = codeSenders, makeCode = () => String(randomInt(1_000_000)).padStart(6, '0') }: { senders?: CodeSenders; makeCode?: () => string } = {},
): Promise<RequestCodeResult> {
  const send = senders[input.channel];
  if (!send) return { ok: false, code: 'channel_unavailable' };
  const code = makeCode();
  const key = [input.channel, input.destination];
  const { rowCount } = await db.query(
    `INSERT INTO member_login_codes (channel, sent_to, code_hash, expires_at) VALUES ($1, $2, $3, now() + make_interval(mins => $4))
     ON CONFLICT (channel, sent_to) DO UPDATE SET code_hash = $3, attempts = 0, sent_at = now(), expires_at = now() + make_interval(mins => $4)
       WHERE member_login_codes.sent_at <= now() - make_interval(secs => $5)`,
    [...key, codeHash(input.channel, input.destination, code), CODE_MINUTES, RESEND_SECONDS],
  );
  if (!rowCount) return { ok: false, code: 'wait' };
  try {
    await send(db, { to: input.destination, code, minutes: CODE_MINUTES, locale: input.locale });
    return { ok: true };
  } catch (err) {
    console.error('member_code_failed', { channel: input.channel, code: (err as { code?: string }).code ?? 'unknown' });
    // Nothing went out, so the guest may try again at once.
    await db.query('DELETE FROM member_login_codes WHERE channel = $1 AND sent_to = $2', key);
    return { ok: false, code: 'send_failed' };
  }
}

/** A newcomer's details. `phone`: E.164, as the route checked it. */
export type NewProfile = { name: string; phone: string | null; consentVersion: string | null; consentLocale: string | null };

export type SignInResult =
  | { ok: true; token: string; memberId: string }
  /** The code is right and nobody has this address: ask for the profile, then send the same code again with it. */
  | { ok: false; code: 'profile_needed' }
  | { ok: false; code: 'wrong_code' | 'expired_code' };

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
export const newMemberCode = () => Array.from({ length: 12 }, () => ALPHABET[randomInt(ALPHABET.length)]).join('');

export async function signIn(
  pool: Pool,
  input: { channel: Channel; destination: string; code: string; locale: string; profile: NewProfile | null },
): Promise<SignInResult> {
  const key = [input.channel, input.destination];
  // Counted before it is compared and outside the transaction below: a burst of guesses cannot share one try, nor a rollback give it back.
  const { rows } = await pool.query<{ code_hash: string }>(
    `UPDATE member_login_codes SET attempts = attempts + 1
      WHERE channel = $1 AND sent_to = $2 AND expires_at > now() AND attempts < $3 RETURNING code_hash`,
    [...key, MAX_TRIES],
  );
  if (!rows[0]) return { ok: false, code: 'expired_code' };
  const given = codeHash(input.channel, input.destination, input.code);
  if (!timingSafeEqual(Buffer.from(given), Buffer.from(rows[0].code_hash))) return { ok: false, code: 'wrong_code' };

  return withTransaction(pool, async (client): Promise<SignInResult> => {
    const byEmail = input.channel === 'email';
    const found = await client.query<{ id: string }>(
      byEmail ? 'SELECT id::text FROM members WHERE email = $1' : 'SELECT id::text FROM members WHERE phone_e164 = $1 AND phone_verified',
      [input.destination],
    );
    let memberId = found.rows[0]?.id;
    if (!memberId && !input.profile) {
      // Whoever knows the code is its owner: the second call, with the profile, is not a guess.
      await client.query('UPDATE member_login_codes SET attempts = 0 WHERE channel = $1 AND sent_to = $2', key);
      return { ok: false, code: 'profile_needed' };
    }
    // The code works once. A double tap waits here for the first one, then finds no code.
    const used = await client.query('DELETE FROM member_login_codes WHERE channel = $1 AND sent_to = $2 AND code_hash = $3', [...key, given]);
    if (!used.rowCount) return { ok: false, code: 'expired_code' };
    if (!memberId) {
      const profile = input.profile!;
      const consent = await agreedPolicyVersion(client, { ...profile, locale: input.locale });
      const created = await client.query<{ id: string }>(
        `INSERT INTO members (code, name, email, phone_e164, phone_verified, locale, consent_version, consent_locale)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id::text`,
        [newMemberCode(), profile.name, byEmail ? input.destination : null, byEmail ? profile.phone : input.destination, !byEmail, input.locale, consent.version, consent.locale],
      );
      memberId = created.rows[0].id;
    }
    const token = randomBytes(32).toString('base64url');
    await client.query('DELETE FROM member_sessions WHERE member_id = $1 AND expires_at <= now()', [memberId]);
    await client.query('INSERT INTO member_sessions (token_hash, member_id, expires_at) VALUES ($1, $2, now() + make_interval(days => $3))', [
      sha256(token),
      memberId,
      SESSION_DAYS,
    ]);
    return { ok: true, token, memberId };
  });
}

/** The member a request's `Authorization: Bearer …` belongs to, or null. */
export async function memberOf(db: Db, headers: Pick<Headers, 'get'>): Promise<string | null> {
  const token = bearer(headers);
  if (!token) return null;
  const { rows } = await db.query<{ id: string }>('SELECT member_id::text AS id FROM member_sessions WHERE token_hash = $1 AND expires_at > now()', [sha256(token)]);
  return rows[0]?.id ?? null;
}

export async function signOut(db: Db, headers: Pick<Headers, 'get'>): Promise<void> {
  const token = bearer(headers);
  if (token) await db.query('DELETE FROM member_sessions WHERE token_hash = $1', [sha256(token)]);
}

const bearer = (headers: Pick<Headers, 'get'>) => headers.get('authorization')?.match(/^Bearer ([\w-]{43})$/)?.[1] ?? null;
