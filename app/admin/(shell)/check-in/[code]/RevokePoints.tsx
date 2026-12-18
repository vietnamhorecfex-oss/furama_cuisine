'use client';

import { useActionState, useId } from 'react';
import { submitKeepingValues } from '@/lib/admin/form';
import { FieldError, FormMessage, invalidField } from '../../_ui/FormMessage';
import { revokeMemberPoints } from '../actions';

/* Take one bill's points back (Editor, Admin; within 7 days): a refund, a wrong amount, the wrong card. The reason goes to the log. */
export function RevokePoints({ id, name }: { id: string; name: string }) {
  const [state, action, pending] = useActionState(revokeMemberPoints, null);
  const uid = useId();
  const submit = submitKeepingValues(action);
  return (
    <form
      method="post"
      onSubmit={(event) => {
        if (window.confirm(`Thu hồi điểm của ${name}? Không hoàn tác được; nhập lại hóa đơn nếu cần.`)) submit(event);
        else event.preventDefault();
      }}
    >
      <input type="hidden" name="id" value={id} />
      <label className="a-visually-hidden" htmlFor={uid}>{`Lý do thu hồi: ${name}`}</label>
      <input id={uid} name="reason" type="text" placeholder="Lý do" maxLength={200} required aria-describedby={`${uid}-error`} aria-invalid={invalidField(state, 'reason')} />
      <button className="a-btn a-btn--ghost a-btn--small" type="submit" disabled={pending} aria-label={`Thu hồi: ${name}`}>
        Thu hồi
      </button>
      <FieldError state={state} name="reason" id={`${uid}-error`} />
      <FormMessage state={state && !state.ok && state.code !== 'invalid' ? state : null} />
    </form>
  );
}
