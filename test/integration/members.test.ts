import { Pool } from 'pg';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { serviceDay } from '@/lib/reservations/lifecycle';
import type { AuditActor } from '@/lib/server/audit';
import type { CodeMessage, CodeSenders } from '@/lib/server/member/channels';
import { cancelCheckIn, checkIn, loadDesk, redeemReward } from '@/lib/server/member/check-in';
import { memberOf, requestCode, signIn, signOut, type NewProfile } from '@/lib/server/member/login';
import { deleteMember, findMembers, listMembers, loadCard, updateProfile } from '@/lib/server/member/members';
import { pointsReport, revokePoints } from '@/lib/server/member/points';
import { getMemberSettings, saveMemberSettings } from '@/lib/server/member/settings';
import { addDays, venueNow } from '@/lib/venue-time';
import { TEST_DATABASE_URL } from '../helpers/db';

/* Furama members on a real database: the one-time code, the card, check-ins counted once, gifts given once. */

const getPool = vi.hoisted(() => vi.fn());
vi.mock('@/db/client', () => ({ getPool }));

import { DELETE as eraseRoute, GET as cardRoute, PATCH as profileRoute } from '@/app/api/app/member/route';
import { POST as codeRoute } from '@/app/api/app/member/code/route';
import { DELETE as signOutRoute, POST as signInRoute } from '@/app/api/app/member/session/route';

let pool: Pool;
const LAN: AuditActor = { id: 'staff-lan', email: 'lan@furama.test', name: 'Lan' };
const PROFILE: NewProfile = { name: 'Trần Minh', phone: '+84905123456', consentVersion: null, consentLocale: null };
const EMAIL = 'minh@example.test';

const sent: CodeMessage[] = [];
const record = async (_db: unknown, m: CodeMessage) => void sent.push(m);
const senders: CodeSenders = { email: record, zalo: null, sms: record };

const ask = (destination = EMAIL, channel: 'email' | 'sms' | 'zalo' = 'email') => requestCode(pool, { channel, destination, locale: 'vi' }, { senders });
const enter = (code: string, profile: NewProfile | null = null, destination = EMAIL, channel: 'email' | 'sms' = 'email') =>
  signIn(pool, { channel, destination, code, locale: 'vi', profile });
const wrong = () => (sent.at(-1)!.code === '000000' ? '000001' : '000000');

async function join(email = EMAIL): Promise<{ id: string; code: string; token: string }> {
  await ask(email);
  const r = await enter(sent.at(-1)!.code, PROFILE, email);
  if (!r.ok) throw new Error(r.code);
  const id = (await memberOf(pool, new Headers({ authorization: `Bearer ${r.token}` })))!;
  return { id, code: (await loadCard(pool, { id }))!.code, token: r.token };
}

/** `n` counted visits before today, on days of their own. */
const past = (memberId: string, n: number, from = 1) =>
  pool.query(
    `INSERT INTO member_check_ins (member_id, restaurant_id, service_day, staff_id, staff_name)
     SELECT $1, 'taya-house', $2::date - d, 's', 'S' FROM generate_series($3::int, $3::int + $4::int - 1) d`,
    [memberId, serviceDay(), from, n],
  );
const scan = (memberCode: string, restaurantId = 'the-fan', db = pool) => checkIn(db, LAN, { memberCode, restaurantId });

const clean = async () => {
  await pool.query('TRUNCATE members, member_login_codes RESTART IDENTITY CASCADE');
  await pool.query(`DELETE FROM reservations WHERE reference LIKE 'FC-MEMB%'`);
  await pool.query(`DELETE FROM audit_log WHERE entity_type IN ('member', 'member_settings')`);
  await pool.query(`DELETE FROM auth_rate_limit WHERE key LIKE '%/api/app/member/%'`);
  await pool.query('UPDATE member_settings SET enabled = true, vnd_per_point = 10000');
  await pool.query('UPDATE member_tiers SET point_rate = 1');
};

describe.skipIf(!TEST_DATABASE_URL)('members (database)', () => {
  beforeAll(() => {
    pool = new Pool({ connectionString: TEST_DATABASE_URL });
    getPool.mockReturnValue(pool);
  });
  beforeEach(async () => {
    sent.length = 0;
    vi.spyOn(console, 'info').mockImplementation(() => {});
    vi.spyOn(console, 'error').mockImplementation(() => {});
    await clean();
  });
  afterEach(() => vi.restoreAllMocks());
  afterAll(async () => {
    await clean();
    await pool.query('UPDATE member_settings SET enabled = false');
    await pool.end();
  });

  it('starts switched off, with the four tiers and the restaurants of the resort and Dining House', async () => {
    const s = await getMemberSettings(pool);
    expect(s.tiers.map((t) => [t.name, t.minVisits])).toEqual([['Hải Vân', 0], ['The Fan', 3], ['Tàya', 8], ['Danaksara', 20]]);
    const { rows } = await pool.query(`SELECT DISTINCT r.destination_id AS d FROM member_restaurants JOIN restaurants r ON r.id = restaurant_id ORDER BY 1`);
    expect(rows.map((r) => r.d)).toEqual(['dining-house', 'resort']);
    expect((await pool.query(`SELECT column_default FROM information_schema.columns WHERE table_name = 'member_settings' AND column_name = 'enabled'`)).rows[0].column_default).toBe('false');
  });

  describe('signing in', () => {
    it('a newcomer is asked for a profile, then the same code creates them, once', async () => {
      expect(await ask()).toEqual({ ok: true });
      const { code } = sent[0];
      expect(code).toMatch(/^\d{6}$/);
      expect(await enter(code)).toEqual({ ok: false, code: 'profile_needed' });
      const [a, b] = await Promise.all([enter(code, PROFILE), enter(code, PROFILE)]); // a double tap
      expect([a.ok, b.ok].sort()).toEqual([false, true]);
      const { rows } = await pool.query('SELECT name, email, phone_e164, phone_verified, consent_version FROM members');
      expect(rows).toEqual([{ name: 'Trần Minh', email: EMAIL, phone_e164: '+84905123456', phone_verified: false, consent_version: expect.stringMatching(/^\d{4}-/) }]);
      expect(await enter(code)).toEqual({ ok: false, code: 'expired_code' });
    });

    it('comes back on a new phone to the same card', async () => {
      const first = await join();
      const again = await ask();
      expect(again).toEqual({ ok: true });
      const r = await enter(sent.at(-1)!.code);
      expect(r.ok && (await memberOf(pool, new Headers({ authorization: `Bearer ${r.token}` })))).toBe(first.id);
    });

    it('stops after 5 wrong tries, even sent all at once, and the right code no longer works', async () => {
      await ask();
      const tries = await Promise.all(Array.from({ length: 12 }, () => enter(wrong())));
      expect(tries.filter((r) => !r.ok && r.code === 'wrong_code')).toHaveLength(5);
      expect(await enter(sent[0].code)).toEqual({ ok: false, code: 'expired_code' });
    });

    it('refuses a code after its 10 minutes, and a second code within a minute', async () => {
      await ask();
      expect(await ask()).toEqual({ ok: false, code: 'wait' });
      await pool.query(`UPDATE member_login_codes SET expires_at = now() - interval '1 second'`);
      expect(await enter(sent[0].code)).toEqual({ ok: false, code: 'expired_code' });
    });

    it('keeps neither the code nor the token, only hashes; signing out ends the session', async () => {
      await ask();
      const stored = JSON.stringify((await pool.query('SELECT * FROM member_login_codes')).rows);
      expect(stored).not.toContain(`"${sent[0].code}"`);
      const r = await enter(sent[0].code, PROFILE);
      const headers = new Headers({ authorization: `Bearer ${r.ok ? r.token : ''}` });
      expect(JSON.stringify((await pool.query('SELECT * FROM member_sessions')).rows)).not.toContain(r.ok ? r.token : '?');
      await signOut(pool, headers);
      expect(await memberOf(pool, headers)).toBeNull();
    });

    it('a failed send does not make the guest wait', async () => {
      const down: CodeSenders = { ...senders, email: async () => Promise.reject(new Error('smtp down')) };
      expect(await requestCode(pool, { channel: 'email', destination: EMAIL, locale: 'vi' }, { senders: down })).toEqual({ ok: false, code: 'send_failed' });
      expect(await ask()).toEqual({ ok: true });
    });

    it('is ready for a phone channel: closed without a sender, and the proved number is the account with one', async () => {
      expect(await ask('+84905123456', 'zalo')).toEqual({ ok: false, code: 'channel_unavailable' });
      await join(); // typed the same number, proved nothing
      await ask('+84905123456', 'sms');
      expect(await enter(sent.at(-1)!.code, null, '+84905123456', 'sms')).toEqual({ ok: false, code: 'profile_needed' });
      expect((await enter(sent.at(-1)!.code, { ...PROFILE, phone: null }, '+84905123456', 'sms')).ok).toBe(true);
      expect((await pool.query('SELECT email, phone_verified FROM members ORDER BY id')).rows).toEqual([{ email: EMAIL, phone_verified: false }, { email: null, phone_verified: true }]);
    });
  });

  describe('checking in', () => {
    it('counts one visit a day per restaurant, however many desks scan at once', async () => {
      const m = await join();
      const results = await Promise.all(Array.from({ length: 6 }, () => scan(m.code)));
      expect(results.filter((r) => r.ok)).toHaveLength(1);
      expect(results.find((r) => !r.ok)).toMatchObject({ code: 'duplicate', params: { at: expect.stringMatching(/^\d\d:\d\d$/) } });
      expect((await scan(m.code, 'hura-izakaya')).ok).toBe(true);
      expect(await loadCard(pool, { code: m.code })).toMatchObject({ visits: 2, tier: { id: 'hai-van' }, next: { id: 'the-fan' }, rewards: [{ tierId: 'hai-van' }] });
    });

    it('gives each tier’s gift once, in the words of that day', async () => {
      const m = await join();
      expect(await scan(m.code)).toMatchObject({ ok: true, data: { visits: 1, tierUp: false, gifts: ['Một ly trà tại Hải Vân Lounge'] } });
      await past(m.id, 1);
      expect(await scan(m.code, 'hura-izakaya')).toMatchObject({ ok: true, data: { visits: 3, tierName: 'The Fan', tierUp: true, gifts: ['Một ly vang tại The Fan'] } });
      expect(await scan(m.code, 'taya-house')).toMatchObject({ ok: true, data: { visits: 4, tierUp: false, gifts: [] } });
    });

    it('forgets visits older than 12 months', async () => {
      const m = await join();
      await past(m.id, 7, 400);
      await past(m.id, 2, 1);
      expect((await loadCard(pool, { id: m.id }))!.visits).toBe(2);
    });

    it('refuses an unknown card, a restaurant that does not take part, and everything while switched off', async () => {
      const m = await join();
      expect(await scan('000000000000')).toEqual({ ok: false, code: 'not_found' });
      expect(await scan(m.code, 'chaoshan-hotpot')).toEqual({ ok: false, code: 'not_found' });
      await pool.query('UPDATE member_settings SET enabled = false');
      expect(await scan(m.code)).toEqual({ ok: false, code: 'not_found' });
    });

    it('a mistaken scan is taken back with the gift it brought, but not a gift already used', async () => {
      const m = await join();
      await past(m.id, 2);
      await scan(m.code);
      const { visits } = await loadDesk(pool);
      expect(visits).toMatchObject([{ memberName: 'Trần Minh', staffName: 'Lan' }]);
      const gifts = (await loadCard(pool, { id: m.id }))!.rewards;
      expect(gifts.map((g) => g.tierId).sort()).toEqual(['hai-van', 'the-fan']);
      expect(await cancelCheckIn(pool, LAN, visits[0].id)).toEqual({ ok: true, data: null });
      expect(await cancelCheckIn(pool, LAN, visits[0].id)).toEqual({ ok: false, code: 'not_found' });
      // Two visits still stand: the first tier's gift is earned, the second's is not.
      expect((await loadCard(pool, { id: m.id }))!).toMatchObject({ visits: 2, rewards: [{ tierId: 'hai-van' }] });

      expect((await scan(m.code)).ok).toBe(true);
      const wine = (await loadCard(pool, { id: m.id }))!.rewards.find((g) => g.tierId === 'the-fan')!;
      await redeemReward(pool, LAN, wine.id);
      await cancelCheckIn(pool, LAN, (await loadDesk(pool)).visits[0].id);
      expect((await loadCard(pool, { id: m.id }))!.rewards.find((g) => g.id === wine.id)?.redeemedOn).toBe(venueNow().date);
    });

    it('a gift is used once, and not after its time', async () => {
      const m = await join();
      await scan(m.code);
      const [gift] = (await loadCard(pool, { id: m.id }))!.rewards;
      const twice = await Promise.all([redeemReward(pool, LAN, gift.id), redeemReward(pool, LAN, gift.id)]);
      expect(twice.filter((r) => r.ok)).toHaveLength(1);
      await pool.query(`UPDATE member_rewards SET redeemed_at = NULL, expires_at = now()`);
      expect((await redeemReward(pool, LAN, gift.id)).ok).toBe(false);
    });

    it('marks the guest’s own confirmed table "Đã đến", and leaves a stranger’s, another day’s and a later one alone', async () => {
      const m = await join();
      const book = (n: number, date: string, time: string, phone: string, email: string | null = null) =>
        pool.query(
          `INSERT INTO reservations (reference, restaurant_id, reserved_on, reserved_at, guests, guest_name, phone, phone_e164, email, status, meal, source)
           VALUES ($1, 'the-fan', $2::date, $3, 2, 'Khách', $4, $4, $5, 'confirmed', 'Dinner', 'web')`,
          [`FC-MEMB000${n}`, date, time, phone, email],
        );
      const now = new Date(`${serviceDay()}T19:00:00+07:00`);
      await book(1, serviceDay(now), '19:00', '+84900000001');
      await book(2, addDays(serviceDay(now), 1), '19:00', '+84905123456');
      await book(3, serviceDay(now), '21:30', '+84905123456');
      await book(4, serviceDay(now), '19:15', '+84900000002', 'Minh@Example.test');
      expect(await checkIn(pool, LAN, { memberCode: m.code, restaurantId: 'the-fan' }, now)).toMatchObject({ ok: true, data: { seated: 'FC-MEMB0004' } });
      const { rows } = await pool.query(`SELECT reference, status FROM reservations WHERE reference LIKE 'FC-MEMB%' ORDER BY 1`);
      expect(rows.map((r) => r.status)).toEqual(['confirmed', 'confirmed', 'confirmed', 'seated']);
    });
  });

  describe('points', () => {
    const bill = (memberCode: string, no: string, vnd: number, restaurantId = 'the-fan', now?: Date) =>
      checkIn(pool, LAN, { memberCode, restaurantId, bill: { no, vnd } }, now);
    const balance = async (id: string) => (await loadCard(pool, { id }))!.points.balance;

    it('a bill earns points at once, at the tier the guest had before this visit', async () => {
      await pool.query(`UPDATE member_tiers SET point_rate = 1.2 WHERE id = 'the-fan'`);
      const m = await join();
      await past(m.id, 2);
      // Two visits: still Hải Vân (×1) before this one, which makes it The Fan.
      expect(await bill(m.code, 'HD-1', 368_000)).toMatchObject({ ok: true, data: { visits: 3, tierUp: true, points: 36, visitedAt: null } });
      // A second bill the same day, now at The Fan's ×1.2; the visit is not counted again.
      expect(await bill(m.code, 'HD-2', 368_000)).toMatchObject({ ok: true, data: { visits: 3, points: 43, visitedAt: expect.stringMatching(/^\d\d:\d\d$/) } });
      expect((await loadCard(pool, { id: m.id }))!).toMatchObject({ visits: 3, points: { balance: 79, expiring: 0, bills: [{ billNo: 'HD-2', points: 43 }, { billNo: 'HD-1' }] } });
    });

    it('one bill number, one card: a second card is refused and nothing is written for it; another restaurant’s same number is its own', async () => {
      const a = await join();
      const b = await join('lan@example.test');
      const both = await Promise.all([bill(a.code, '0042', 200_000), bill(b.code, '0042', 200_000)]);
      expect(both.filter((r) => r.ok)).toHaveLength(1);
      const refused = both.findIndex((r) => !r.ok);
      expect(both[refused]).toEqual({ ok: false, code: 'bill_taken' });
      const loser = refused === 0 ? a : b;
      expect((await loadCard(pool, { id: loser.id }))!).toMatchObject({ visits: 0, points: { balance: 0, bills: [] } });
      expect(await bill(loser.code, '0042', 200_000)).toEqual({ ok: false, code: 'bill_taken' });
      expect((await bill(loser.code, '0042', 200_000, 'hura-izakaya')).ok).toBe(true);
    });

    it('an Editor takes a bill back within 7 days, with a reason; the number may then go on the right card', async () => {
      const a = await join();
      const b = await join('lan@example.test');
      await bill(a.code, '77', 500_000);
      const [entry] = (await loadCard(pool, { id: a.id }))!.points.bills;
      expect(entry).toMatchObject({ points: 50, revoked: false, revocable: true });
      const late = new Date(Date.now() + 8 * 86_400_000);
      expect(await revokePoints(pool, LAN, { id: entry.id, reason: 'Sai thẻ' }, late)).toEqual({ ok: false, code: 'not_found' });
      expect(await revokePoints(pool, LAN, { id: entry.id, reason: 'Sai thẻ' })).toEqual({ ok: true, data: null });
      expect(await revokePoints(pool, LAN, { id: entry.id, reason: 'Sai thẻ' })).toEqual({ ok: false, code: 'not_found' });
      expect((await loadCard(pool, { id: a.id }))!.points).toMatchObject({ balance: 0, bills: [{ revoked: true, revocable: false }] });
      expect((await bill(b.code, '77', 500_000)).ok).toBe(true);
      expect(await balance(b.id)).toBe(50);
      const { rows } = await pool.query(`SELECT action FROM audit_log WHERE entity_type = 'member' AND action LIKE 'member.points%' ORDER BY id`);
      expect(rows.map((r) => r.action)).toEqual(['member.points', 'member.points_revoke', 'member.points']);
    });

    it('points end 12 months after their bill, and the card warns 30 days before', async () => {
      const m = await join();
      await bill(m.code, 'OLD', 120_000);
      await bill(m.code, 'NEW', 90_000, 'hura-izakaya');
      await pool.query(`UPDATE member_points SET expires_at = now() + interval '10 days' WHERE bill_no = 'OLD'`);
      expect((await loadCard(pool, { id: m.id }))!.points).toMatchObject({ balance: 21, expiring: 12, expiringOn: addDays(venueNow().date, 10) });
      await pool.query(`UPDATE member_points SET expires_at = now() - interval '1 second' WHERE bill_no = 'OLD'`);
      expect((await loadCard(pool, { id: m.id }))!.points).toMatchObject({ balance: 9, expiring: 0 });
    });

    it('Finance’s report lists every bill of the days asked, taken-back ones with who and why', async () => {
      const m = await join();
      await bill(m.code, 'R1', 250_000);
      const [entry] = (await loadCard(pool, { id: m.id }))!.points.bills;
      await revokePoints(pool, LAN, { id: entry.id, reason: 'Khách hoàn tiền' });
      const today = venueNow().date;
      expect(await pointsReport(pool, today, today)).toEqual([
        expect.objectContaining({ billNo: 'R1', billVnd: 250_000, points: 25, memberCode: m.code, staff: 'Lan', revokedOn: today, revokedBy: 'Lan', reason: 'Khách hoàn tiền' }),
      ]);
      expect(await pointsReport(pool, addDays(today, -3), addDays(today, -1))).toEqual([]);
    });
  });

  it('staff find a card by code, email, phone or name; the list pages by the newest', async () => {
    const m = await join();
    await join('lan.anh@example.test');
    for (const q of [m.code.toLowerCase(), `${m.code.slice(0, 4)} ${m.code.slice(4)}`, 'MINH@example']) expect((await findMembers(pool, q)).map((r) => r.id), q).toEqual([m.id]);
    for (const q of ['0905 123 456', '+84905123456', 'trần']) expect(await findMembers(pool, q), q).toHaveLength(2);
    for (const q of ['%', '%%', 'x', '']) expect(await findMembers(pool, q), q).toEqual([]);
    const page = await listMembers(pool, { limit: 1 });
    expect((await listMembers(pool, { limit: 1, before: page.next })).rows.map((r) => r.id)).toEqual([m.id]);
  });

  it('erases a member whole: card, visits, gifts, points, sessions; the log keeps no name or address', async () => {
    const m = await join();
    await checkIn(pool, LAN, { memberCode: m.code, restaurantId: 'the-fan', bill: { no: 'E1', vnd: 100_000 } });
    await updateProfile(pool, m.id, { name: 'Minh Trần', phone: null });
    expect(await deleteMember(pool, LAN, m.id)).toBe(true);
    for (const t of ['members', 'member_check_ins', 'member_rewards', 'member_points', 'member_sessions', 'member_login_codes']) {
      expect((await pool.query(`SELECT count(*)::int AS n FROM ${t}`)).rows[0].n, t).toBe(0);
    }
    const log = JSON.stringify((await pool.query(`SELECT * FROM audit_log WHERE entity_type = 'member'`)).rows);
    expect(log).toContain('member.delete');
    for (const secret of ['Minh', EMAIL, '905123456']) expect(log).not.toContain(secret);
  });

  it('settings: a stale form is refused with who saved first; a save keeps gifts already given', async () => {
    await pool.query(`INSERT INTO staff_user (id, name, email, email_verified, role) VALUES ('staff-lan', 'Lan', 'lan@furama.test', true, 'reception') ON CONFLICT (id) DO NOTHING`);
    const before = await getMemberSettings(pool);
    try {
      const m = await join();
      await scan(m.code);
      const tiers = before.tiers.map((t) => (t.id === 'hai-van' ? { ...t, giftVi: 'Cà phê', giftEn: 'Coffee' } : t));
      expect(await saveMemberSettings(pool, LAN, { ...before, tiers, restaurantIds: ['the-fan', 'no-such'] })).toEqual({ ok: true, data: null });
      expect(await saveMemberSettings(pool, LAN, before)).toMatchObject({ ok: false, code: 'conflict', params: { by: 'Lan' } });
      const now = await getMemberSettings(pool);
      expect(now.restaurantIds).toEqual(['the-fan']);
      expect((await loadCard(pool, { id: m.id }))!.rewards[0].giftVi).toBe('Một ly trà tại Hải Vân Lounge');
    } finally {
      await saveMemberSettings(pool, LAN, { ...before, token: (await getMemberSettings(pool)).token });
      await pool.query(`DELETE FROM staff_user WHERE id = 'staff-lan'`);
    }
  });

  describe('the app’s routes', () => {
    const IP = '203.0.113.88';
    const call = (route: (r: Request) => Promise<Response>, method: string, body?: unknown, token?: string) =>
      route(new Request('http://localhost/api/app/member', { method, headers: { 'x-forwarded-for': IP, ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) }));
    const address = { channel: 'email', to: ` ${EMAIL.toUpperCase()} `, lang: 'ko' };

    it('a whole life: code by email, join, card, change, sign out, erase', async () => {
      vi.stubEnv('EMAIL_DELIVERY', 'log');
      const log = vi.mocked(console.info);
      expect((await call(codeRoute, 'POST', address)).status).toBe(200);
      const mail = String(log.mock.calls.flat().find((l) => String(l).includes('[email:log]')));
      const code = mail.match(/subject: (\d{6}) is your Furama sign-in code/)![1]; // Korean is off on the site: English
      expect(mail).toContain(`to=${EMAIL}`);

      const asked = await call(signInRoute, 'POST', { ...address, code });
      expect([asked.status, await asked.json()]).toEqual([409, { error: 'profile_needed' }]);
      const profile = { name: 'Minh', phone: '0905 123 456', consent: true };
      const noConsent = await call(signInRoute, 'POST', { ...address, code, profile: { ...profile, consent: false } });
      expect([noConsent.status, await noConsent.json()]).toEqual([400, { error: 'invalid', field: 'consent' }]);
      const joined = await call(signInRoute, 'POST', { ...address, code, profile });
      const { token, card } = (await joined.json()) as { token: string; card: { name: string } };
      expect(card.name).toBe('Minh');

      expect(await (await call(cardRoute, 'GET', undefined, token)).json()).toMatchObject({ name: 'Minh', phone: '+84905123456', visits: 0, tier: { id: 'hai-van' }, tiers: expect.any(Array) });
      expect(await (await call(profileRoute, 'PATCH', { name: 'Minh Trần', phone: '' }, token)).json()).toMatchObject({ name: 'Minh Trần', phone: null });
      expect(await (await call(profileRoute, 'PATCH', { name: 'Minh', phone: '12' }, token)).json()).toEqual({ error: 'invalid', field: 'phone' });
      expect((await call(eraseRoute, 'DELETE', undefined, token)).status).toBe(200);
      expect((await call(cardRoute, 'GET', undefined, token)).status).toBe(401);
      expect((await call(signOutRoute, 'DELETE', undefined, token)).status).toBe(200);
      vi.unstubAllEnvs();
    });

    it('sends one address at most 6 codes an hour, whoever asks', async () => {
      vi.stubEnv('EMAIL_DELIVERY', 'log');
      const statuses: number[] = [];
      for (let i = 0; i < 7; i++) {
        statuses.push((await call(codeRoute, 'POST', address)).status);
        await pool.query(`UPDATE member_login_codes SET sent_at = sent_at - interval '2 minutes'`);
      }
      expect(statuses).toEqual([200, 200, 200, 200, 200, 200, 429]);
      expect(JSON.stringify((await pool.query(`SELECT key FROM auth_rate_limit`)).rows)).not.toContain(EMAIL);
      vi.unstubAllEnvs();
    });

    it('answers nothing while the programme is off, and limits an address', async () => {
      await pool.query('UPDATE member_settings SET enabled = false');
      expect((await call(codeRoute, 'POST', address)).status).toBe(404);
      expect((await call(cardRoute, 'GET')).status).toBe(404);
      for (let i = 0; i < 29; i++) await call(codeRoute, 'POST', address);
      expect((await call(codeRoute, 'POST', address)).status).toBe(429);
      expect((await call(codeRoute, 'POST', { channel: 'email', to: 'not an address', lang: 'vi' })).status).toBe(400);
    });
  });
});
