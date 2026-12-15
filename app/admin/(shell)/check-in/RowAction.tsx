'use client';

import { useActionState } from 'react';
import { submitKeepingValues } from '@/lib/admin/form';
import { FormMessage } from '../_ui/FormMessage';
import { cancelMemberCheckIn, redeemMemberReward } from './actions';

const KINDS = {
  cancel: { action: cancelMemberCheckIn, label: 'Hủy', confirm: 'Hủy lượt check-in này? Quà vừa nhận nhờ lượt này (nếu chưa dùng) cũng bị thu lại.', className: 'a-btn a-btn--ghost a-btn--small' },
  redeem: { action: redeemMemberReward, label: 'Đã dùng', confirm: 'Đánh dấu quà này đã dùng? Không hoàn tác được.', className: 'a-btn a-btn--small' },
} as const;

/* One button on one row of the desk, asked about first: neither can be taken back. `name`: what it acts on, for a screen reader. */
export function RowAction({ kind, id, name }: { kind: keyof typeof KINDS; id: string; name: string }) {
  const { action, label, confirm, className } = KINDS[kind];
  const [state, dispatch, pending] = useActionState(action, null);
  const submit = submitKeepingValues(dispatch);
  return (
    <form
      method="post"
      onSubmit={(event) => {
        if (window.confirm(confirm)) submit(event);
        else event.preventDefault();
      }}
    >
      <input type="hidden" name="id" value={id} />
      <button className={className} type="submit" disabled={pending} aria-label={`${label}: ${name}`}>
        {label}
      </button>
      <FormMessage state={state && !state.ok ? state : null} />
    </form>
  );
}
