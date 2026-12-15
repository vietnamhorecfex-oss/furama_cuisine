import { NextResponse } from 'next/server';
import { z } from 'zod';
import { getPool } from '@/db/client';
import { catalogLanguage } from '@/lib/i18n/catalog';
import { guestLocale } from '@/lib/i18n/site-locales';
import { AiError } from '@/lib/server/ai-error';
import { answerGuest } from '@/lib/server/ai/chat';
import { clientIp } from '@/lib/server/client-ip';
import { getHomeContent } from '@/lib/server/content/home-content';
import { getRestaurants } from '@/lib/server/content/restaurants';
import { overLimit } from '@/lib/server/guard/rate-limit';

/*
 * The mobile app's dining assistant: the conversation so far in, one answer
 * and the restaurants it names out. The facts are the site's own cached
 * content. When this refuses or fails (the feature is off, the budget is
 * spent, Vertex is down) the app answers by itself from the content it holds,
 * so every failure here is a short code, never a message for the guest.
 */

const PER_ADDRESS = 20;
const WINDOW_MS = 10 * 60_000;
const reply = (status: number, body: object) => NextResponse.json(body, { status, headers: { 'cache-control': 'no-store' } });

const Body = z.object({
  lang: z.string().refine((code) => catalogLanguage(code)),
  turns: z
    .array(z.object({ from: z.enum(['guest', 'assistant']), text: z.string().trim().min(1).max(1500) }))
    .min(1)
    .max(12)
    .refine((turns) => turns.at(-1)?.from === 'guest' && turns.every((t) => t.from === 'assistant' || t.text.length <= 500)),
});

export async function POST(request: Request) {
  const body = Body.safeParse(await request.json().catch(() => null));
  if (!body.success) return reply(400, { error: 'invalid' });
  const { lang, turns } = body.data;
  try {
    const ip = clientIp(request.headers);
    if (ip && (await overLimit(`${ip}|/api/app/chat`, PER_ADDRESS, WINDOW_MS))) return reply(429, { error: 'too_many_requests' });
    const locale = guestLocale(lang);
    const [restaurants, home] = await Promise.all([getRestaurants(locale), getHomeContent(locale)]);
    const facts = {
      restaurants: restaurants.map((r) => ({
        id: r.id,
        name: r.name,
        type: r.type,
        cuisines: r.cuisines,
        place: r.dest,
        meals: r.meals,
        phone: r.phone?.display,
        onlineBooking: r.bookingEnabled,
      })),
      places: home.destinations.filter((d) => d.kind === 'venue').map((d) => ({ id: d.id, name: d.name, address: d.address, phone: d.phone?.display })),
      offers: home.offers.map((o) => ({ restaurant: o.restaurantId, title: o.title, detail: o.detail })),
      experiences: home.experiences.map((e) => ({ title: e.title, detail: e.blurb })),
    };
    return reply(200, await answerGuest(getPool(), { turns, locale: lang, facts, signal: request.signal }));
  } catch (err) {
    const code = err instanceof AiError ? err.code : 'unavailable';
    if (code !== 'ai_off') console.error('app_chat_failed', { code, name: err instanceof Error ? err.name : typeof err });
    return reply(503, { error: code });
  }
}
