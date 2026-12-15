'use server';

import { refresh } from 'next/cache';
import { cookies } from 'next/headers';
import { z } from '@/lib/admin/zod';
import { getPool } from '@/db/client';
import { MEMBER_CODE } from '@/lib/members/tiers';
import { actionError, type ActionResult } from '@/lib/server/action-result';
import { auditActor, requirePermission } from '@/lib/server/dal/session';
import { cancelCheckIn, checkIn, redeemReward, type CheckInResult } from '@/lib/server/member/check-in';
import { deleteMember, findMembers, type MemberRow } from '@/lib/server/member/members';
import { DESK_COOKIE } from './desk';

/*
 * The front desk (members:check-in: Lễ tân, Editor and Admin alike). A card is
 * looked up with a POST, never a ?q= in the address: a guest's name or phone
 * must not reach the history or a log (phase-4 ruling SEC-2).
 */

const Id = z.string().regex(/^\d{1,18}$/);

export async function checkInMember(_prev: CheckInResult | ActionResult | null, formData: FormData): Promise<CheckInResult | ActionResult> {
  try {
    const staff = await requirePermission({ members: ['check-in'] });
    const input = z
      .object({ memberCode: z.string().regex(MEMBER_CODE), restaurantId: z.string().min(1, 'Chọn nhà hàng.').max(64) })
      .parse({ memberCode: formData.get('memberCode'), restaurantId: formData.get('restaurantId') ?? '' });
    const result = await checkIn(getPool(), auditActor(staff), input);
    // This phone stands at one restaurant: the next scan starts with it chosen.
    (await cookies()).set(DESK_COOKIE, input.restaurantId, { httpOnly: true, sameSite: 'lax', path: '/admin', maxAge: 60 * 60 * 24 * 30 });
    refresh();
    return result;
  } catch (err) {
    return actionError(err);
  }
}

export async function cancelMemberCheckIn(_prev: ActionResult | null, formData: FormData): Promise<ActionResult> {
  try {
    const staff = await requirePermission({ members: ['check-in'] });
    const result = await cancelCheckIn(getPool(), auditActor(staff), Id.parse(formData.get('id')));
    refresh();
    return result;
  } catch (err) {
    return actionError(err);
  }
}

export async function redeemMemberReward(_prev: ActionResult | null, formData: FormData): Promise<ActionResult> {
  try {
    const staff = await requirePermission({ members: ['check-in'] });
    const result = await redeemReward(getPool(), auditActor(staff), Id.parse(formData.get('id')));
    refresh();
    return result;
  } catch (err) {
    return actionError(err);
  }
}

export async function searchMembers(_prev: ActionResult<MemberRow[]> | null, formData: FormData): Promise<ActionResult<MemberRow[]>> {
  try {
    await requirePermission({ members: ['check-in'] });
    const { q } = z.object({ q: z.string().trim().min(2, 'Nhập ít nhất 2 ký tự.').max(120) }).parse({ q: formData.get('q') ?? '' });
    return { ok: true, data: await findMembers(getPool(), q) };
  } catch (err) {
    return actionError(err);
  }
}

export async function eraseMember(id: string): Promise<ActionResult> {
  try {
    const staff = await requirePermission({ members: ['delete'] });
    const gone = await deleteMember(getPool(), auditActor(staff), Id.parse(id));
    return gone ? { ok: true, data: null } : { ok: false, code: 'not_found' };
  } catch (err) {
    return actionError(err);
  }
}
