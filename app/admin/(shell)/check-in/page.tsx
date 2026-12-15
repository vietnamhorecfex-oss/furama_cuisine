import type { Metadata } from 'next';
import Link from 'next/link';
import { getPool } from '@/db/client';
import { requirePagePermission } from '@/lib/server/dal/session';
import { loadDesk } from '@/lib/server/member/check-in';
import { membersEnabled } from '@/lib/server/member/settings';
import { PageHeader } from '../_ui/PageHeader';
import { StatusBadge } from '../reservations/_ui/StatusBadge';
import { MemberSearch } from './MemberSearch';
import { RowAction } from './RowAction';

// Request-time like the whole admin (app/admin/layout.tsx); also opts navigations between admin pages out of dev instant validation (instant-navigation.md:568).
export const instant = false;

export const metadata: Metadata = { title: 'Check-in' };

/* The front desk's home: how to scan, a search for a guest without the QR, today's check-ins and today's tables. */
export default async function CheckInPage() {
  await requirePagePermission({ members: ['check-in'] });
  const pool = getPool();
  const [on, { visits, bookings }] = await Promise.all([membersEnabled(pool), loadDesk(pool)]);
  return (
    <>
      <PageHeader title="Check-in" lede="Mở camera của điện thoại này, quét mã QR trên thẻ của khách rồi mở liên kết hiện ra." />
      {on ? null : <p className="a-warn">Chương trình thành viên đang tắt, nên chưa check-in được.</p>}
      <MemberSearch />
      <div className="a-dash-grid">
        <section aria-labelledby="desk-visits" className="a-card-row">
          <div className="a-panel-head">
            <h2 id="desk-visits">{`Đã check-in hôm nay (${visits.length})`}</h2>
          </div>
          {visits.length === 0 ? (
            <p className="a-empty">Chưa có lượt nào.</p>
          ) : (
            <ul className="a-mini-list">
              {visits.map((v) => (
                <li key={v.id}>
                  <span className="a-mini-when">{v.at}</span>
                  <span className="a-mini-who">
                    <Link href={`/admin/check-in/${v.memberCode}`}>{v.memberName}</Link>
                    <small>{`${v.restaurantName} · ${v.staffName}`}</small>
                  </span>
                  <RowAction kind="cancel" id={v.id} name={`${v.memberName}, ${v.restaurantName}`} />
                </li>
              ))}
            </ul>
          )}
        </section>
        <section aria-labelledby="desk-bookings" className="a-card-row">
          <div className="a-panel-head">
            <h2 id="desk-bookings">{`Đặt bàn hôm nay (${bookings.length})`}</h2>
          </div>
          {bookings.length === 0 ? (
            <p className="a-empty">Không có bàn nào đã xác nhận.</p>
          ) : (
            <ul className="a-mini-list">
              {bookings.map((b) => (
                <li key={b.reference}>
                  <span className="a-mini-when">{b.time}</span>
                  <span className="a-mini-who">
                    {b.name}
                    <small>{`${b.guests} khách · ${b.restaurantName} · ${b.reference}`}</small>
                  </span>
                  <StatusBadge status={b.status} />
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>
    </>
  );
}
