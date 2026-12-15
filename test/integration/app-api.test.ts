import { afterAll, afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

/* after() throws outside a request scope (E468): collect the drain instead, as submit-reservation.test.ts does. */
const afterTasks = vi.hoisted(() => [] as (() => unknown)[]);
vi.mock('next/server', async (importOriginal) => ({
  ...(await importOriginal<typeof import('next/server')>()),
  after: (task: () => unknown) => void afterTasks.push(task),
}));

import { POST } from '@/app/api/reservations/route';
import { getPool } from '@/db/client';
import { overLimit } from '@/lib/server/guard/rate-limit';

/* The mobile app's JSON booking (app/api/reservations) and the per-address counter it guards with. */

const request = {
  restaurant: 'taya-house',
  date: '2026-10-02',
  time: '19:00',
  guests: 2,
  name: 'Nguyễn Minh Anh',
  phone: '0905 000 000',
  email: '',
  note: '',
  consent: true,
  honeypot: '',
};
const sql = (text: string, values: unknown[] = []) => getPool().query(text, values);
const post = (body: unknown, ip = '203.0.113.7') =>
  POST(new Request('http://test/api/reservations', { method: 'POST', body: JSON.stringify(body), headers: { 'x-forwarded-for': ip } }));

describe.skipIf(!process.env.TEST_DATABASE_URL)('the app API (database)', () => {
  beforeEach(async () => {
    afterTasks.length = 0;
    await sql('DELETE FROM notification_recipients');
    await sql('DELETE FROM reservations');
    await sql('DELETE FROM closures');
    await sql(`DELETE FROM auth_rate_limit WHERE key LIKE '%|/api/%'`);
    await sql('UPDATE restaurants SET booking_enabled = true, max_party = NULL, auto_confirm = NULL, lead_minutes = NULL, window_days = NULL');
    await sql('UPDATE booking_settings SET window_days = 14, lead_minutes = 30, max_party = 12, auto_confirm = false, same_day_cutoff = NULL');
    vi.useFakeTimers({ toFake: ['Date'] });
    vi.setSystemTime(new Date('2026-10-01T18:00:00Z')); // 01:00 on 2 Oct in Da Nang
  });
  afterEach(() => vi.useRealTimers());
  afterAll(() => getPool().end());

  it('counts per key within the window and starts over after it', async () => {
    const t = 1_000_000;
    for (let i = 0; i < 3; i++) expect(await overLimit('k|/api/x', 3, 60_000, t + i)).toBe(false);
    expect(await overLimit('k|/api/x', 3, 60_000, t + 10)).toBe(true);
    expect(await overLimit('other|/api/x', 3, 60_000, t + 10)).toBe(false);
    expect(await overLimit('k|/api/x', 3, 60_000, t + 60_000)).toBe(false);
  });

  it('books as the web form does, and answers the reference', async () => {
    const res = await post(request);
    expect(res.status).toBe(201);
    const body = await res.json();
    expect(body).toMatchObject({ ok: true, data: { date: '2026-10-02', status: 'requested' } });
    expect(body.data.reference).toMatch(/^FC-[0-9A-HJKMNP-TV-Z]{8}$/);
    expect(afterTasks).toHaveLength(1);
  });

  it('refuses a filled honeypot, a bad body and a rule the booking breaks, with the codes the web knows', async () => {
    expect(await (await post({ ...request, honeypot: 'x' })).json()).toEqual({ ok: false, code: 'bot_blocked' });
    expect((await post({ ...request, consent: false })).status).toBe(400);
    expect(await (await post({ ...request, consent: false })).json()).toEqual({ ok: false, code: 'consent_required' });
    const tooMany = await post({ ...request, guests: 40 });
    expect(tooMany.status).toBe(422);
    expect((await tooMany.json()).code).toBe('party_too_large');
    expect((await sql('SELECT count(*)::int AS n FROM reservations')).rows[0].n).toBe(0);
  });

  it('stops an address after ten tries in ten minutes', async () => {
    for (let i = 0; i < 10; i++) await post({ ...request, consent: false }, '198.51.100.1');
    const res = await post(request, '198.51.100.1');
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ ok: false, code: 'bot_blocked' });
    expect((await post(request, '198.51.100.2')).status).toBe(201);
  });
});
