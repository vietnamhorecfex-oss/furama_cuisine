import { z } from './zod';

/*
 * "Hạng và quà" (/admin/settings/members): the form's flat fields
 * (name.<tier>, min.<tier>, …) read into one value and checked as a whole.
 * Errors come back under the field's own name, next to its input.
 */

const Tier = z
  .object({
    id: z.string().regex(/^[a-z][a-z0-9-]{0,39}$/),
    name: z.string().trim().min(1, 'Nhập tên hạng.').max(40, 'Tối đa 40 ký tự.'),
    minVisits: z.coerce.number({ error: 'Nhập số lần.' }).int('Nhập số nguyên.').min(0, 'Không nhỏ hơn 0.').max(1000, 'Tối đa 1000.'),
    giftVi: z.string().trim().max(160, 'Tối đa 160 ký tự.').transform((s) => s || null),
    giftEn: z.string().trim().max(160, 'Tối đa 160 ký tự.').transform((s) => s || null),
    giftDays: z.coerce.number({ error: 'Nhập số ngày.' }).int('Nhập số nguyên.').min(1, 'Ít nhất 1 ngày.').max(730, 'Tối đa 730 ngày.'),
    pointRate: z.coerce
      .number({ error: 'Nhập hệ số, ví dụ 1,2.' })
      .min(1, 'Không nhỏ hơn 1.')
      .max(3, 'Tối đa 3.')
      .refine((r) => Number.isInteger(Math.round(r * 1e6) / 1e4), 'Tối đa hai chữ số thập phân.'),
  })
  .refine((t) => (t.giftVi === null) === (t.giftEn === null), { path: ['giftEn'], message: 'Nhập quà bằng cả hai ngôn ngữ, hoặc để trống cả hai.' });

const Settings = z
  .object({
    token: z.string().regex(/^\d+$/),
    enabled: z.boolean(),
    vndPerPoint: z.coerce.number({ error: 'Nhập số tiền.' }).int('Nhập số nguyên.').min(1000, 'Ít nhất 1.000đ.').max(1_000_000, 'Tối đa 1.000.000đ.'),
    restaurantIds: z.array(z.string().min(1).max(64)).max(200),
    tiers: z.array(Tier).min(1),
  })
  .superRefine(({ tiers }, ctx) => {
    if (tiers[0].minVisits !== 0) ctx.addIssue({ code: 'custom', path: ['tiers', 0, 'minVisits'], message: 'Hạng đầu tiên bắt đầu từ 0.' });
    for (let i = 1; i < tiers.length; i++) {
      if (tiers[i].minVisits <= tiers[i - 1].minVisits) ctx.addIssue({ code: 'custom', path: ['tiers', i, 'minVisits'], message: 'Phải lớn hơn mốc của hạng trước.' });
    }
  });

export type MemberSettingsValue = z.infer<typeof Settings>;

/** The tiers in the order the form lists them (hidden `tier` fields). */
export function parseMemberSettings(
  form: FormData,
): { ok: true; value: MemberSettingsValue } | { ok: false; code: 'invalid'; fieldErrors: Record<string, string[]> } {
  const text = (name: string) => String(form.get(name) ?? '');
  const ids = form.getAll('tier').map(String);
  const parsed = Settings.safeParse({
    token: text('token'),
    enabled: form.get('enabled') === 'on',
    vndPerPoint: text('vndPerPoint').replace(/[.,\s]/g, '') || undefined,
    restaurantIds: form.getAll('restaurant').map(String),
    tiers: ids.map((id) => ({
      id,
      name: text(`name.${id}`),
      // '' would coerce to 0: an emptied box is a mistake, not "from the first visit".
      minVisits: text(`minVisits.${id}`).trim() || undefined,
      giftVi: text(`giftVi.${id}`),
      giftEn: text(`giftEn.${id}`),
      giftDays: text(`giftDays.${id}`).trim() || undefined,
      // A Vietnamese keyboard writes 1,2.
      pointRate: text(`pointRate.${id}`).trim().replace(',', '.') || undefined,
    })),
  });
  if (parsed.success) return { ok: true, value: parsed.data };
  const fieldErrors: Record<string, string[]> = {};
  for (const issue of parsed.error.issues) {
    const [list, i, field] = issue.path;
    const name = list === 'tiers' && typeof i === 'number' ? `${String(field)}.${ids[i]}` : String(list);
    (fieldErrors[name] ??= []).push(issue.message);
  }
  return { ok: false, code: 'invalid', fieldErrors };
}
