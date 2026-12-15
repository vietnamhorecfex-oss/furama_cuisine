import 'server-only';
import { NextResponse } from 'next/server';
import { getPool } from '@/db/client';
import { clientIp } from '@/lib/server/client-ip';
import { overLimit } from '@/lib/server/guard/rate-limit';
import { memberOf } from './login';
import { membersEnabled } from './settings';

/*
 * What the app's member routes share (app/api/app/member/*): short error
 * codes the app has words for, nothing cached, a limit per address, and no
 * route that answers while the programme is off.
 */

export const reply = (status: number, body: object) => NextResponse.json(body, { status, headers: { 'cache-control': 'no-store' } });

const WINDOW_MS = 10 * 60_000;

/** Runs `handle` for an address within its limit, while the programme is on. */
export async function guarded(request: Request, route: string, perAddress: number, handle: () => Promise<Response>): Promise<Response> {
  try {
    const ip = clientIp(request.headers);
    if (ip && (await overLimit(`${ip}|/api/app/member/${route}`, perAddress, WINDOW_MS))) return reply(429, { error: 'too_many_requests' });
    if (!(await membersEnabled(getPool()))) return reply(404, { error: 'members_off' });
    return await handle();
  } catch (err) {
    console.error('app_member_failed', { route, name: err instanceof Error ? err.name : typeof err });
    return reply(503, { error: 'unavailable' });
  }
}

/** As `guarded`, for the signed-in member of the request. */
export function signedIn(request: Request, route: string, handle: (memberId: string) => Promise<Response>): Promise<Response> {
  // The app asks every few seconds while the QR is on the screen, and a restaurant's wifi is one address.
  return guarded(request, route, 600, async () => {
    const id = await memberOf(getPool(), request.headers);
    return id ? handle(id) : reply(401, { error: 'signed_out' });
  });
}
