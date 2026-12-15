'use client';

import Link from 'next/link';
import { useActionState } from 'react';
import { submitKeepingValues } from '@/lib/admin/form';
import { FieldError, FormMessage, invalidField } from '../_ui/FormMessage';
import { searchMembers } from './actions';

/* Finds a card without its QR: a flat battery, a new phone. The answer stays on the page; nothing goes in the address. */
export function MemberSearch() {
  const [state, action, pending] = useActionState(searchMembers, null);
  return (
    <form className="a-search" role="search" method="post" onSubmit={submitKeepingValues(action)}>
      <label htmlFor="member-q">Tìm theo tên, số điện thoại, email hoặc mã thẻ</label>
      <div className="a-search-row">
        <input id="member-q" name="q" type="search" autoComplete="off" aria-describedby="member-q-error" aria-invalid={invalidField(state, 'q')} />
        <button className="a-btn" type="submit" disabled={pending}>
          {pending ? 'Đang tìm…' : 'Tìm'}
        </button>
      </div>
      {state?.ok ? (
        state.data.length === 0 ? (
          <p className="a-lede" role="status">
            Không có thành viên nào khớp.
          </p>
        ) : (
          <ul className="a-mini-list a-mini-list--pair" aria-label="Thành viên tìm thấy">
            {state.data.map((m) => (
              <li key={m.id}>
                <span className="a-mini-who">
                  <Link href={`/admin/check-in/${m.code}`}>{m.name}</Link>
                  <small>{[m.phone, m.email].filter(Boolean).join(' · ')}</small>
                </span>
                <span className="a-tag">{m.tierName}</span>
              </li>
            ))}
          </ul>
        )
      ) : (
        <>
          <FormMessage state={state} />
          <FieldError state={state} name="q" id="member-q-error" />
        </>
      )}
    </form>
  );
}
