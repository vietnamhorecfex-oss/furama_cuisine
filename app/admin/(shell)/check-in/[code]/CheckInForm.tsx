'use client';

import { useActionState, useId } from 'react';
import { submitKeepingValues } from '@/lib/admin/form';
import type { ActionResult } from '@/lib/server/action-result';
import type { CheckInResult } from '@/lib/server/member/check-in';
import { FormMessage } from '../../_ui/FormMessage';
import { checkInMember } from '../actions';

type Props = { memberCode: string; restaurants: { id: string; name: string }[]; chosen: string };

/** What the desk says to the guest: the count, a new tier, a gift, the table that is now marked "Đã đến". */
function done(data: Extract<CheckInResult, { ok: true }>['data']): string[] {
  return [
    `Đã check-in. Lượt thứ ${data.visits} trong 12 tháng.`,
    ...(data.tierUp ? [`Khách vừa lên hạng ${data.tierName}!`] : []),
    ...data.gifts.map((g) => `Quà mới: ${g}.`),
    ...(data.seated ? [`Đặt bàn ${data.seated} đã chuyển sang “Đã đến”.`] : []),
  ];
}

export function CheckInForm({ memberCode, restaurants, chosen }: Props) {
  const [state, action, pending] = useActionState<CheckInResult | ActionResult | null, FormData>(checkInMember, null);
  const id = useId();
  const data = state?.ok ? (state.data as Extract<CheckInResult, { ok: true }>['data']) : null;
  const twice = state && !state.ok && state.code === 'duplicate' ? state.params?.at : null;
  return (
    <form className="a-card-row" method="post" onSubmit={submitKeepingValues(action)} aria-label="Check-in">
      <input type="hidden" name="memberCode" value={memberCode} />
      <div className="a-field">
        <label htmlFor={id}>Khách đang ở nhà hàng nào?</label>
        <select id={id} name="restaurantId" defaultValue={chosen} key={chosen} required>
          <option value="">Chọn nhà hàng</option>
          {restaurants.map((r) => (
            <option key={r.id} value={r.id}>
              {r.name}
            </option>
          ))}
        </select>
      </div>
      <p className="a-muted">Mỗi bàn một lượt. Không tính bữa sáng kèm phòng.</p>
      {data ? (
        <div className="a-notice" role="status">
          {done(data).map((line) => (
            <p key={line}>{line}</p>
          ))}
        </div>
      ) : twice ? (
        <p className="a-warn" role="alert">{`Khách đã check-in ở đây hôm nay lúc ${twice}. Không tính thêm lượt.`}</p>
      ) : (
        <FormMessage state={state as ActionResult | null} />
      )}
      <button className="a-btn" type="submit" disabled={pending}>
        {pending ? 'Đang ghi…' : 'Check-in'}
      </button>
    </form>
  );
}
