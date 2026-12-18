'use client';

import { useActionState, useId } from 'react';
import { submitKeepingValues } from '@/lib/admin/form';
import type { MemberSettings, MemberTier } from '@/lib/server/member/settings';
import { FieldError, FormMessage, invalidField } from '../../_ui/FormMessage';
import { saveMembers } from './actions';

const FIELDS = [
  { key: 'name', label: 'Tên hạng', type: 'text', wide: false },
  { key: 'minVisits', label: 'Từ số lần ghé (12 tháng)', type: 'number', wide: false },
  { key: 'giftVi', label: 'Quà khi lên hạng (tiếng Việt)', type: 'text', wide: true },
  { key: 'giftEn', label: 'Quà khi lên hạng (tiếng Anh)', type: 'text', wide: true },
  { key: 'giftDays', label: 'Quà dùng trong (ngày)', type: 'number', wide: false },
  { key: 'pointRate', label: 'Hệ số điểm (1–3)', type: 'text', wide: false },
] as const satisfies readonly { key: keyof MemberTier; label: string; type: string; wide: boolean }[];

export function MembersForm({ settings: s, restaurants }: { settings: MemberSettings; restaurants: { id: string; name: string }[] }) {
  const [state, action, pending] = useActionState(saveMembers, null);
  const uid = useId();
  return (
    <form method="post" onSubmit={submitKeepingValues(action)} key={s.token} noValidate aria-label="Hạng và quà">
      <input type="hidden" name="token" value={s.token} />
      <FormMessage state={state} success="Đã lưu." />
      <div className="a-card-row">
        <label className="a-check">
          <input type="checkbox" name="enabled" defaultChecked={s.enabled} />
          Mở chương trình thành viên cho khách trong app
        </label>
        <p className="a-muted">Chỉ mở khi chính sách bảo mật đã nói về chương trình này, và các nhà hàng đã đồng ý với phần quà bên dưới.</p>
      </div>
      <div className="a-card-row">
        <div className="a-field">
          <label htmlFor={`${uid}-vnd`}>Số tiền đủ điều kiện cho 1 điểm (đồng)</label>
          <input id={`${uid}-vnd`} name="vndPerPoint" type="text" inputMode="numeric" defaultValue={s.vndPerPoint} aria-describedby={`${uid}-vnd-error`} aria-invalid={invalidField(state, 'vndPerPoint')} />
          <FieldError state={state} name="vndPerPoint" id={`${uid}-vnd-error`} />
        </div>
        <p className="a-muted">Điểm của một hóa đơn: tiền món làm tròn xuống theo mức này, nhân hệ số của hạng khách đang có. Đổi mức chỉ áp dụng cho hóa đơn nhập sau đó.</p>
      </div>
      {s.tiers.map((tier) => (
        <fieldset className="a-card-row" key={tier.id}>
          <legend>{`Hạng ${tier.name}`}</legend>
          <input type="hidden" name="tier" value={tier.id} />
          <div className="a-grid-form">
            {FIELDS.map((f) => {
              const name = `${f.key}.${tier.id}`;
              const id = `${uid}-${name}`;
              return (
                <div className={f.wide ? 'a-field a-field--wide' : 'a-field'} key={f.key}>
                  <label htmlFor={id}>{f.label}</label>
                  <input id={id} name={name} type={f.type} defaultValue={tier[f.key] ?? ''} aria-describedby={`${id}-error`} aria-invalid={invalidField(state, name)} />
                  <FieldError state={state} name={name} id={`${id}-error`} />
                </div>
              );
            })}
          </div>
        </fieldset>
      ))}
      <fieldset className="a-card-row">
        <legend>Nhà hàng tham gia</legend>
        {restaurants.map((r) => (
          <label className="a-check" key={r.id}>
            <input type="checkbox" name="restaurant" value={r.id} defaultChecked={s.restaurantIds.includes(r.id)} />
            {r.name}
          </label>
        ))}
      </fieldset>
      <button className="a-btn" type="submit" disabled={pending}>
        {pending ? 'Đang lưu…' : 'Lưu'}
      </button>
    </form>
  );
}
