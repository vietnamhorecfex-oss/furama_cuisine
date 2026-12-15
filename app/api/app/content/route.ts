import { NextResponse } from 'next/server';
import { getPool } from '@/db/client';
import { BOOKING_ERROR_CODES, bookingErrorParams } from '@/lib/booking-errors';
import { guestLocale } from '@/lib/i18n/site-locales';
import { getHomeContent } from '@/lib/server/content/home-content';
import { getPolicyVersion } from '@/lib/server/content/legal';
import { getRestaurants } from '@/lib/server/content/restaurants';
import { getStrings } from '@/lib/server/content/strings';
import { openChannels } from '@/lib/server/member/channels';
import { membersEnabled } from '@/lib/server/member/settings';

/*
 * What the mobile app (mobile/) shows, for one language: the guest site's own
 * cached loaders, so a CMS save reaches the app as it reaches the pages. A
 * language that is off or unknown falls back to the default, as guestLocale
 * does for email. The consent text and its policy version go with it, since
 * the app sends them back with a booking (POST /api/reservations), and the
 * booking's error copy.
 */

const POLICY_KEYS = ['booking.privacy_notice', 'booking.consent', 'member.consent'] as const;
const ERROR_KEYS = BOOKING_ERROR_CODES.map((c) => `error.${c}` as const);

export async function GET(request: Request) {
  const locale = guestLocale(new URL(request.url).searchParams.get('lang') ?? '');
  try {
    const [restaurants, home, policy, text, members] = await Promise.all([
      getRestaurants(locale),
      getHomeContent(locale),
      getPolicyVersion(locale),
      getStrings(locale, [...POLICY_KEYS, ...ERROR_KEYS]),
      // The one uncached read here: a database that is away must not take the cached restaurants down with it.
      membersEnabled(getPool()).catch((err) => {
        console.error('app_content_members_failed', { name: err instanceof Error ? err.name : typeof err });
        return false;
      }),
    ]);
    return NextResponse.json(
      {
        locale,
        restaurants,
        destinations: home.destinations,
        cuisines: home.cuisines,
        offers: home.offers,
        stories: home.stories,
        experiences: home.experiences,
        // The booking's failure copy (CMS-editable, as on the web) and the values its {placeholders} fall back to.
        errors: Object.fromEntries(BOOKING_ERROR_CODES.map((c) => [c, text[`error.${c}`]])),
        errorParams: bookingErrorParams(''),
        // The member card: null while the programme is off, and the app then shows no sign of it.
        members: members ? { channels: openChannels(), consent: text['member.consent'] } : null,
        policy: { version: policy.version, locale: policy.consentLocale, notice: text['booking.privacy_notice'], consent: text['booking.consent'] },
      },
      { headers: { 'cache-control': 'public, max-age=300' } },
    );
  } catch (err) {
    console.error('app_content_failed', { name: err instanceof Error ? err.name : typeof err });
    return NextResponse.json({ error: 'unavailable' }, { status: 503, headers: { 'cache-control': 'no-store' } });
  }
}
