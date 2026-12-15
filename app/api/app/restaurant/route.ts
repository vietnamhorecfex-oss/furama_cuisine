import { NextResponse } from 'next/server';
import { guestLocale } from '@/lib/i18n/site-locales';
import { getRestaurantDetail } from '@/lib/server/content/restaurants';

/* One restaurant's page for the mobile app (?slug=&lang=): the same cached loader as /[lang]/restaurants/[slug]. */

/** The shape of restaurants.slug; anything else cannot exist. */
const SLUG = /^[a-z0-9][a-z0-9-]{0,63}$/;

export async function GET(request: Request) {
  const params = new URL(request.url).searchParams;
  const slug = params.get('slug') ?? '';
  if (!SLUG.test(slug)) return NextResponse.json({ error: 'not_found' }, { status: 404 });
  try {
    const detail = await getRestaurantDetail(slug, guestLocale(params.get('lang') ?? ''));
    if (!detail) return NextResponse.json({ error: 'not_found' }, { status: 404 });
    return NextResponse.json(detail, { headers: { 'cache-control': 'public, max-age=300' } });
  } catch (err) {
    console.error('app_restaurant_failed', { name: err instanceof Error ? err.name : typeof err });
    return NextResponse.json({ error: 'unavailable' }, { status: 503, headers: { 'cache-control': 'no-store' } });
  }
}
