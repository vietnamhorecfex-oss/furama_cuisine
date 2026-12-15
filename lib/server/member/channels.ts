import 'server-only';
import { createHash } from 'node:crypto';
import { createElement } from 'react';
import type { Db } from '@/db/client';
import { GUEST_EMAIL } from '@/lib/booking';
import { formatMessage } from '@/lib/i18n/format';
import { resolveStrings } from '@/lib/i18n/resolve';
import { guestLocale, SITE_LOCALE_ROWS } from '@/lib/i18n/site-locales';
import { toE164 } from '@/lib/phone';
import { loadStringRows } from '@/lib/server/content/strings.queries';
import { sendEmail } from '@/lib/server/email/send';
import { BookingEmail } from '@/lib/server/email/templates/booking';

/*
 * How a one-time code reaches a guest. Email works today. Zalo and SMS have
 * their place in the database, the API and the app, and no provider yet: to
 * connect one, write its sender below and the app offers the choice by
 * itself (GET /api/app/content lists the channels that have one).
 */
export const CHANNELS = ['email', 'zalo', 'sms'] as const;
export type Channel = (typeof CHANNELS)[number];

export type CodeMessage = { to: string; code: string; minutes: number; locale: string };
export type CodeSender = (db: Db, message: CodeMessage) => Promise<void>;
export type CodeSenders = Record<Channel, CodeSender | null>;

const KEYS = [
  'email.member.code.subject',
  'email.member.code.heading',
  'email.member.code.intro',
  'email.member.code.label',
  'email.common.footer_guest',
] as const;

const emailCode: CodeSender = async (db, { to, code, minutes, locale: wanted }) => {
  const locale = guestLocale(wanted);
  const { defaultLocale, rows } = await loadStringRows(locale, KEYS, db);
  const text = resolveStrings(rows, KEYS, locale, defaultLocale);
  const t = (key: (typeof KEYS)[number], params?: Record<string, string | number>) => formatMessage(text[key], params, locale);
  const subject = t('email.member.code.subject', { code });
  await sendEmail({
    to,
    subject,
    react: createElement(BookingEmail, {
      lang: SITE_LOCALE_ROWS.find((l) => l.code === locale)?.bcp47 ?? locale,
      preview: subject,
      heading: t('email.member.code.heading'),
      intro: t('email.member.code.intro', { minutes }),
      details: [{ label: t('email.member.code.label'), value: code }],
      footer: t('email.common.footer_guest'),
    }),
    // Becomes the Message-ID, which mail servers keep: a hash, never the code or the address.
    idempotencyKey: `member:${createHash('sha256').update(`${to}:${code}:${Date.now()}`).digest('hex').slice(0, 24)}`,
  });
};

export const codeSenders: CodeSenders = { email: emailCode, zalo: null, sms: null };

export const openChannels = (senders: CodeSenders = codeSenders): Channel[] => CHANNELS.filter((c) => senders[c]);

/** The one spelling an address or a number is stored and looked up by; null when it is neither. */
export function destinationOf(channel: Channel, raw: string): string | null {
  const value = raw.trim();
  if (channel !== 'email') return value.length <= 40 ? toE164(value) : null;
  // The length first: GUEST_EMAIL is quadratic on a hostile string (lib/server/booking/input.ts).
  return value.length <= 254 && GUEST_EMAIL.test(value) ? value.toLowerCase() : null;
}
