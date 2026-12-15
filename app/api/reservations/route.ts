import { NextResponse } from 'next/server';
import type { ReservationResult } from '@/app/actions';
import { createWebReservation } from '@/lib/server/booking/create';
import { honeypotFilled, parseReservationInput } from '@/lib/server/booking/input';
import { clientIp } from '@/lib/server/client-ip';
import { drainAfterCommit } from '@/lib/server/email/after-commit';
import { outboxEffects } from '@/lib/server/email/outbox';
import { overLimit } from '@/lib/server/guard/rate-limit';

/*
 * The mobile app's booking (mobile/): the same path as submitReservation
 * (app/actions.ts), as JSON over HTTP, since a native app cannot call a
 * Server Action. BotID needs the browser script, so this route guards with
 * the honeypot and a per-address limit instead; the per-phone daily limit,
 * the duplicate index and every booking rule run in createWebReservation as
 * for the web. The body is the drawer's (lib/server/booking/input.ts), the
 * answer is ReservationResult.
 */

const PER_ADDRESS = 10;
const WINDOW_MS = 10 * 60_000;
const NO_STORE = { 'cache-control': 'no-store' };
const reply = (status: number, body: ReservationResult) => NextResponse.json(body, { status, headers: NO_STORE });

export async function POST(request: Request) {
  const input: unknown = await request.json().catch(() => null);
  if (honeypotFilled(input)) {
    console.warn('[booking] refused as a bot', { by: 'honeypot', via: 'app' });
    return reply(403, { ok: false, code: 'bot_blocked' });
  }
  try {
    // Off Vercel there may be no forwarded address: nothing to key on, so no limit (local and CI only).
    // bot_blocked, not too_many_requests: that code's copy speaks of the phone number's daily limit.
    const ip = clientIp(request.headers);
    if (ip && (await overLimit(`${ip}|/api/reservations`, PER_ADDRESS, WINDOW_MS))) return reply(429, { ok: false, code: 'bot_blocked' });
    const parsed = parseReservationInput(input);
    if (!parsed.ok) return reply(400, parsed);
    const result = await createWebReservation(parsed.value, { effects: outboxEffects() });
    if (!result.ok) return reply(422, result);
    drainAfterCommit(result.outboxIds);
    return reply(201, { ok: true, data: { reference: result.reference, date: result.date, status: result.status } });
  } catch (err) {
    console.error('[booking] app booking failed', { name: err instanceof Error ? err.name : typeof err });
    return reply(503, { ok: false, code: 'network' });
  }
}
