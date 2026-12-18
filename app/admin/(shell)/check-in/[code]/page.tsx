import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import Link from 'next/link';
import { notFound } from 'next/navigation';
import { getPool } from '@/db/client';
import { formatIsoDayVi } from '@/lib/admin/format';
import { MEMBER_CODE } from '@/lib/members/tiers';
import { roleCan } from '@/lib/server/auth/permissions';
import { requirePagePermission } from '@/lib/server/dal/session';
import { loadDesk } from '@/lib/server/member/check-in';
import { loadCard } from '@/lib/server/member/members';
import { membersEnabled } from '@/lib/server/member/settings';
import { PageHeader } from '../../_ui/PageHeader';
import { DESK_COOKIE } from '../desk';
import { RowAction } from '../RowAction';
import { CheckInForm } from './CheckInForm';
import { EraseMember } from './EraseMember';
import { RevokePoints } from './RevokePoints';

// Request-time like the whole admin (app/admin/layout.tsx); also opts navigations between admin pages out of dev instant validation (instant-navigation.md:568).
export const instant = false;

export const metadata: Metadata = { title: 'Thẻ thành viên' };

/* Where a scanned card lands: who it is, the check-in, the gifts to give, then what the card has seen. */
export default async function MemberCardPage({ params }: { params: Promise<{ code: string }> }) {
  const staff = await requirePagePermission({ members: ['check-in'] });
  const { code } = await params;
  const pool = getPool();
  const member = MEMBER_CODE.test(code) ? await loadCard(pool, { code }) : null;
  if (!member) notFound();
  const [on, { restaurants }, jar] = await Promise.all([membersEnabled(pool), loadDesk(pool), cookies()]);
  const last = jar.get(DESK_COOKIE)?.value ?? '';
  const open = member.rewards.filter((r) => !r.redeemedOn && !r.expired);
  const canRevoke = roleCan(staff.role, { members: ['revoke'] });
  const { points } = member;
  return (
    <>
      <PageHeader
        back={<Link href="/admin/check-in">← Check-in</Link>}
        title={member.name}
        lede={
          <>
            <span className="a-tag">{`Hạng ${member.tier.name}`}</span>
            {` ${member.visits} lượt trong 12 tháng${member.next ? `, còn ${member.next.minVisits - member.visits} lượt nữa lên ${member.next.name}` : ''}.`}
          </>
        }
      />
      {on ? (
        <CheckInForm memberCode={member.code} restaurants={restaurants} chosen={restaurants.some((r) => r.id === last) ? last : ''} />
      ) : (
        <p className="a-warn">Chương trình thành viên đang tắt, nên chưa check-in được.</p>
      )}
      <section aria-labelledby="member-points" className="a-card-row">
        <h2 id="member-points">{`Điểm: ${points.balance}`}</h2>
        {points.expiring > 0 && points.expiringOn ? <p className="a-muted">{`${points.expiring} điểm hết hạn từ ${formatIsoDayVi(points.expiringOn)}.`}</p> : null}
        {points.bills.length === 0 ? (
          <p className="a-empty">Chưa có hóa đơn nào.</p>
        ) : (
          <ul className="a-mini-list a-mini-list--stack">
            {points.bills.map((b) => (
              <li key={b.id}>
                <span className="a-mini-who">
                  {b.revoked ? <s>{`${b.points} điểm`}</s> : `${b.points} điểm`}
                  <small>{`${b.restaurantName} · HĐ ${b.billNo} · ${b.billVnd.toLocaleString('vi-VN')}đ · ${formatIsoDayVi(b.day)}${b.revoked ? ' · đã thu hồi' : ''}`}</small>
                </span>
                {canRevoke && b.revocable ? <RevokePoints id={b.id} name={`hóa đơn ${b.billNo}`} /> : null}
              </li>
            ))}
          </ul>
        )}
      </section>
      <section aria-labelledby="member-gifts" className="a-card-row">
        <h2 id="member-gifts">{`Quà chưa dùng (${open.length})`}</h2>
        {open.length === 0 ? (
          <p className="a-empty">Không có quà nào.</p>
        ) : (
          <ul className="a-mini-list a-mini-list--pair">
            {open.map((r) => (
              <li key={r.id}>
                <span className="a-mini-who">
                  {r.giftVi}
                  <small>{`Dùng trước ${formatIsoDayVi(r.expiresOn)}`}</small>
                </span>
                <RowAction kind="redeem" id={r.id} name={r.giftVi} />
              </li>
            ))}
          </ul>
        )}
      </section>
      <section aria-labelledby="member-history" className="a-card-row">
        <h2 id="member-history">Các lần ghé gần đây</h2>
        {member.history.length === 0 ? (
          <p className="a-empty">Chưa có lần nào.</p>
        ) : (
          <ul className="a-mini-list a-mini-list--pair">
            {member.history.map((v) => (
              <li key={v.id}>
                <span className="a-mini-who">{v.restaurantName}</span>
                <span className="a-muted">{formatIsoDayVi(v.day)}</span>
              </li>
            ))}
          </ul>
        )}
        <p className="a-muted a-contact">{[member.phone, member.email, `tham gia ${formatIsoDayVi(member.since)}`].filter(Boolean).join(' · ')}</p>
      </section>
      {roleCan(staff.role, { members: ['delete'] }) ? <EraseMember id={member.id} name={member.name} /> : null}
    </>
  );
}
