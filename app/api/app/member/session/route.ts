import { getPool } from '@/db/client';
import { guarded, reply } from '@/lib/server/member/http';
import { refusedField, SignInBody } from '@/lib/server/member/input';
import { signIn, signOut } from '@/lib/server/member/login';
import { loadCard } from '@/lib/server/member/members';

/*
 * Signing in and out of the app. A newcomer's right code answers
 * `profile_needed`; the app then sends the same code again with the name, the
 * phone and the consent, and that creates the member.
 */

const PER_ADDRESS = 60;

export async function POST(request: Request) {
  const body = SignInBody.safeParse(await request.json().catch(() => null));
  if (!body.success) return reply(400, { error: 'invalid', field: refusedField(body.error) });
  const { channel, to, lang, code, profile } = body.data;
  return guarded(request, 'session', PER_ADDRESS, async () => {
    const result = await signIn(getPool(), {
      channel,
      destination: to,
      code,
      locale: lang,
      profile: profile ? { name: profile.name, phone: profile.phone, consentVersion: profile.consentVersion ?? null, consentLocale: profile.consentLocale ?? null } : null,
    });
    if (result.ok) return reply(200, { token: result.token, card: await loadCard(getPool(), { id: result.memberId }) });
    return reply(result.code === 'profile_needed' ? 409 : 401, { error: result.code });
  });
}

export async function DELETE(request: Request) {
  return guarded(request, 'session', PER_ADDRESS, async () => {
    await signOut(getPool(), request.headers);
    return reply(200, { ok: true });
  });
}
