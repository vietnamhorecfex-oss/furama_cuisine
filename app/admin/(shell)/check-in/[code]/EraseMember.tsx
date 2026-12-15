'use client';

import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import type { ActionResult } from '@/lib/server/action-result';
import { FormMessage } from '../../_ui/FormMessage';
import { eraseMember } from '../actions';

/* A guest asks to be forgotten and cannot do it in the app. Admin only; for good. */
export function EraseMember({ id, name }: { id: string; name: string }) {
  const router = useRouter();
  const [pending, start] = useTransition();
  const [state, setState] = useState<ActionResult | null>(null);
  return (
    <div className="a-danger-zone">
      <button
        className="a-btn a-btn--danger"
        type="button"
        disabled={pending}
        onClick={() => {
          if (!window.confirm(`Xóa ${name} cùng thẻ, lịch sử và quà? Không hoàn tác được.`)) return;
          start(async () => {
            const result = await eraseMember(id);
            setState(result);
            if (result.ok) router.replace('/admin/members');
          });
        }}
      >
        Xóa thành viên
      </button>
      <FormMessage state={state && !state.ok ? state : null} />
    </div>
  );
}
