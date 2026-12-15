'use server';

import { refresh } from 'next/cache';
import { getPool } from '@/db/client';
import { parseMemberSettings } from '@/lib/admin/member-schemas';
import { actionError, type ActionResult } from '@/lib/server/action-result';
import { auditActor, requirePermission } from '@/lib/server/dal/session';
import { saveMemberSettings } from '@/lib/server/member/settings';

/* "Hạng và quà" (Admin only). Nothing of it is cached: a save applies at the next scan. */
export async function saveMembers(_prev: ActionResult | null, formData: FormData): Promise<ActionResult> {
  try {
    const staff = await requirePermission({ settings: ['update'] });
    const input = parseMemberSettings(formData);
    if (!input.ok) return input;
    const result = await saveMemberSettings(getPool(), auditActor(staff), input.value);
    if (result.ok) refresh();
    return result;
  } catch (err) {
    return actionError(err);
  }
}
