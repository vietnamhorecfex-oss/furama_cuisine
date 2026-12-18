import { toCsv } from '@/lib/admin/csv';
import { z } from '@/lib/admin/zod';
import { getPool } from '@/db/client';
import { requirePermission } from '@/lib/server/dal/session';
import { pointsReport } from '@/lib/server/member/points';

/*
 * Finance's CSV of the bills the desks typed in (taken-back ones too), to
 * check against iPos: GET /api/admin/points?from=YYYY-MM-DD&to=YYYY-MM-DD,
 * service days in Da Nang, at most 93 of them.
 */

const Day = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);
const Range = z
  .object({ from: Day, to: Day })
  .refine(({ from, to }) => from <= to && Date.parse(to) - Date.parse(from) <= 92 * 86_400_000);

const HEAD = ['Ngày', 'Giờ', 'Nhà hàng', 'Số hóa đơn', 'Tiền món (đ)', 'Điểm', 'Mã thẻ', 'Nhân viên nhập', 'Thu hồi ngày', 'Người thu hồi', 'Lý do'];

export async function GET(request: Request): Promise<Response> {
  try {
    await requirePermission({ members: ['read'] });
  } catch {
    return new Response('Forbidden', { status: 403 });
  }
  const url = new URL(request.url);
  const range = Range.safeParse({ from: url.searchParams.get('from'), to: url.searchParams.get('to') });
  if (!range.success) return new Response('from, to: YYYY-MM-DD, at most 93 days', { status: 400 });
  const rows = await pointsReport(getPool(), range.data.from, range.data.to);
  const lines = [HEAD, ...rows.map((r) => [r.day, r.time, r.restaurant, r.billNo, r.billVnd, r.points, r.memberCode, r.staff, r.revokedOn, r.revokedBy, r.reason])];
  return new Response(toCsv(lines), {
    headers: {
      'content-type': 'text/csv; charset=utf-8',
      'content-disposition': `attachment; filename="diem-${range.data.from}-${range.data.to}.csv"`,
      'cache-control': 'no-store',
    },
  });
}
