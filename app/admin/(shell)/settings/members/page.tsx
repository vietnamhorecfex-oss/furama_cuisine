import type { Metadata } from 'next';
import { getPool } from '@/db/client';
import { requirePagePermission } from '@/lib/server/dal/session';
import { getMemberSettings } from '@/lib/server/member/settings';
import { listRestaurantBookings } from '@/lib/server/booking/config';
import { MembersForm } from './MembersForm';

// Request-time like the whole admin (app/admin/layout.tsx); also opts navigations between admin pages out of dev instant validation (instant-navigation.md:568).
export const instant = false;

export const metadata: Metadata = { title: 'Hạng và quà' };

export default async function MemberSettingsPage() {
  // Before any query: an Editor gets the 403 view.
  await requirePagePermission({ settings: ['read'] });
  const pool = getPool();
  const [settings, restaurants] = await Promise.all([getMemberSettings(pool), listRestaurantBookings(pool)]);
  return (
    <>
      <h1>Hạng và quà</h1>
      <p className="a-lede">Mỗi lần nhân viên quét thẻ là một lượt. Đổi ở đây có hiệu lực từ lần quét tiếp theo; quà đã tặng giữ nguyên nội dung cũ.</p>
      <MembersForm settings={settings} restaurants={restaurants.map((r) => ({ id: r.id, name: r.name }))} />
    </>
  );
}
