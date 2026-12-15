import 'server-only';
import { z } from 'zod';
import { LOCALE_CODE_RE } from '@/lib/i18n/locales';
import { toE164 } from '@/lib/phone';
import { CHANNELS, destinationOf } from './channels';

/* What the app sends to the member routes, checked. A field that fails is named by its path. */

const lang = z.string().max(35).regex(LOCALE_CODE_RE);
const name = z.string().trim().min(2).max(120);
/** Optional: '' or null is no number; anything else must be one. */
const phone = z
  .string()
  .trim()
  .max(40, { abort: true })
  .nullish()
  .transform((p, ctx) => {
    if (!p) return null;
    const e164 = toE164(p);
    if (!e164) ctx.addIssue({ code: 'custom', message: 'phone' });
    return e164;
  });

const destination = <T extends { channel: (typeof CHANNELS)[number]; to: string }>(v: T, ctx: z.RefinementCtx) => {
  const to = destinationOf(v.channel, v.to);
  if (!to) ctx.addIssue({ code: 'custom', path: ['to'], message: 'destination' });
  return { ...v, to: to ?? '' };
};
const address = { channel: z.enum(CHANNELS), to: z.string().max(254), lang };

export const CodeBody = z.object(address).transform(destination);

export const SignInBody = z
  .object({
    ...address,
    code: z.string().regex(/^\d{6}$/),
    /** Only for a newcomer, and only with the consent box ticked. */
    profile: z
      .object({
        name,
        phone,
        consent: z.literal(true),
        consentVersion: z.string().max(20).nullish().catch(null),
        consentLocale: z.string().max(35).nullish().catch(null),
      })
      .nullish(),
  })
  .transform(destination);

export const ProfileBody = z.object({ name, phone });

/** The first field refused, for the app to point at. */
export const refusedField = (error: z.ZodError): string => String(error.issues[0]?.path.at(-1) ?? 'body');
