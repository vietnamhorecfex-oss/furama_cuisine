import { createHash } from 'node:crypto';
import { getPool } from '@/db/client';
import { overLimit } from '@/lib/server/guard/rate-limit';
import { guarded, reply } from '@/lib/server/member/http';
import { CodeBody, refusedField } from '@/lib/server/member/input';
import { requestCode } from '@/lib/server/member/login';

/* The app asks for a sign-in code. The answer is the same for a member and a stranger. */

// Guests of the resort share one address on its wifi.
const PER_ADDRESS = 30;
/** Codes one email or number may be sent in an hour: no stranger fills someone's inbox, or buys more guesses. */
const PER_DESTINATION = 6;
const STATUS = { channel_unavailable: 400, wait: 429, send_failed: 503 } as const;

export async function POST(request: Request) {
  const body = CodeBody.safeParse(await request.json().catch(() => null));
  if (!body.success) return reply(400, { error: 'invalid', field: refusedField(body.error) });
  const { channel, to, lang } = body.data;
  return guarded(request, 'code', PER_ADDRESS, async () => {
    const key = `${createHash('sha256').update(to).digest('hex')}|/api/app/member/code`;
    if (await overLimit(key, PER_DESTINATION, 60 * 60_000)) return reply(429, { error: 'too_many_requests' });
    const result = await requestCode(getPool(), { channel, destination: to, locale: lang });
    return result.ok ? reply(200, { ok: true }) : reply(STATUS[result.code], { error: result.code });
  });
}
