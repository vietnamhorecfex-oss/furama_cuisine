import type { Metadata } from 'next';
import Link from 'next/link';
import { getPool } from '@/db/client';
import { formatIsoDayVi } from '@/lib/admin/format';
import { serviceDay } from '@/lib/reservations/lifecycle';
import { requirePagePermission } from '@/lib/server/dal/session';
import { listMembers } from '@/lib/server/member/members';
import { MemberSearch } from '../check-in/MemberSearch';
import { PageHeader } from '../_ui/PageHeader';

// Request-time like the whole admin (app/admin/layout.tsx); also opts navigations between admin pages out of dev instant validation (instant-navigation.md:568).
export const instant = false;

export const metadata: Metadata = { title: 'Thành viên' };

export default async function MembersPage({ searchParams }: { searchParams: Promise<{ sau?: string | string[] }> }) {
  await requirePagePermission({ members: ['read'] });
  const { sau } = await searchParams;
  const before = typeof sau === 'string' && /^\d{1,18}$/.test(sau) ? sau : null;
  const { rows, next } = await listMembers(getPool(), { before });
  const today = serviceDay();
  return (
    <>
      <PageHeader title="Thành viên" lede="Khách đã tham gia trong app, mới nhất trước. Lượt: số lần check-in trong 12 tháng." />
      <MemberSearch />
      <form className="a-card-row" method="get" action="/api/admin/points" aria-label="Báo cáo điểm">
        <h2>Báo cáo điểm cho Finance</h2>
        <div className="a-grid-form">
          <div className="a-field">
            <label htmlFor="points-from">Từ ngày</label>
            <input id="points-from" name="from" type="date" defaultValue={`${today.slice(0, 8)}01`} required />
          </div>
          <div className="a-field">
            <label htmlFor="points-to">Đến ngày</label>
            <input id="points-to" name="to" type="date" defaultValue={today} required />
          </div>
        </div>
        <p className="a-muted">Mọi hóa đơn quầy đã nhập, kể cả hóa đơn đã thu hồi, để đối soát với iPos. Tối đa 93 ngày một lần.</p>
        <button className="a-btn a-btn--ghost" type="submit">
          Tải CSV
        </button>
      </form>
      {rows.length === 0 ? (
        <p className="a-empty">Chưa có thành viên nào.</p>
      ) : (
        <div className="a-table-scroll">
          <table className="a-table a-table--stack a-table--cards">
            <thead>
              <tr>
                <th scope="col">Tên</th>
                <th scope="col">Hạng</th>
                <th scope="col">Lượt</th>
                <th scope="col">Liên hệ</th>
                <th scope="col">Tham gia</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((m) => (
                <tr key={m.id}>
                  <td data-label="Tên">
                    <Link href={`/admin/check-in/${m.code}`}>{m.name}</Link>
                  </td>
                  <td data-label="Hạng">{m.tierName}</td>
                  <td data-label="Lượt">{m.visits}</td>
                  <td data-label="Liên hệ" className="a-contact">
                    {m.email}
                    {m.phone ? <small className="a-sub">{m.phone}</small> : null}
                  </td>
                  <td data-label="Tham gia">{formatIsoDayVi(m.since)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {next || before ? (
        <nav className="a-pager" aria-label="Phân trang">
          {before ? <Link href="/admin/members">← Trang đầu</Link> : null}
          {next ? <Link href={`/admin/members?sau=${next}`}>Trang sau →</Link> : null}
        </nav>
      ) : null}
    </>
  );
}
