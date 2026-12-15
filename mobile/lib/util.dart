/*
 * The guest form's checks and the search fold, as the web has them
 * (lib/booking.ts validate, lib/search fold). The server checks again.
 */

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

bool validName(String s) => s.trim().length >= 2;
bool validPhone(String s) => s.replaceAll(RegExp(r'\D'), '').length >= 8;
bool validEmail(String s) => s.trim().isEmpty || _email.hasMatch(s.trim());

const _marked =
    'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
final _plain =
    '${'a' * 17}${'e' * 11}${'i' * 5}${'o' * 17}${'u' * 11}${'y' * 5}d';

/// Lower case without Vietnamese marks, so "pho cuon" finds "Phố Cuốn".
/// shortcut: Vietnamese letters only (the web folds by NFD), widen when a language with other marks is switched on.
String fold(String s) {
  final out = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = _marked.indexOf(ch);
    out.write(i < 0 ? ch : _plain[i]);
  }
  return out.toString();
}

/// Services merged by meal, as the web does (lib/booking/client.ts mealGroups): two lunch services
/// (a cooking class at 11:00 and at 14:00) are one "Lunch". A meal is closed only when all its services are.
List<Map<String, dynamic>> mealGroups(List<dynamic> periods) {
  final groups = <String, Map<String, dynamic>>{};
  for (final p in periods.cast<Map<String, dynamic>>()) {
    final g = groups.putIfAbsent(
      p['meal'] as String,
      () => {
        'meal': p['meal'],
        'closed': true,
        'slots': <Map<String, dynamic>>[],
      },
    );
    if (p['closed'] == true) {
      g['reason'] ??= p['reason'];
      continue;
    }
    g['closed'] = false;
    (g['slots'] as List<Map<String, dynamic>>).addAll(
      (p['slots'] as List).cast<Map<String, dynamic>>(),
    );
  }
  for (final g in groups.values) {
    (g['slots'] as List<Map<String, dynamic>>).sort(
      (a, b) => (a['time'] as String).compareTo(b['time'] as String),
    );
    if (g['closed'] == false) g.remove('reason');
  }
  return groups.values.toList();
}

/// "{max}" and friends filled from `params`.
String fill(String text, Map<String, Object?> params) => text.replaceAllMapped(
  RegExp(r'\{(\w+)\}'),
  (m) => params[m[1]]?.toString() ?? m[0]!,
);

const _weekdays = {
  'vi': ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  'th': ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'],
  'ko': ['월', '화', '수', '목', '금', '토', '일'],
  'ja': ['月', '火', '水', '木', '金', '土', '日'],
  'zh-hans': ['周一', '周二', '周三', '周四', '周五', '周六', '周日'],
};
const _monEn = 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec';

/// A weekday label for an ISO date ("2026-10-02" → "T6" / "Fri" / "金").
String weekday(String iso, String lang) =>
    (_weekdays[lang] ?? _weekdays['en']!)[DateTime.parse(iso).weekday - 1];

/// "T6, 2/10", "Fri 2 Oct", "ศ. 2/10", "10월 2일 (금)", "10月2日(金)" or "10月2日 周五".
String shortDate(String iso, String lang) {
  final d = DateTime.parse(iso);
  final wd = weekday(iso, lang);
  return switch (lang) {
    'vi' => '$wd, ${d.day}/${d.month}',
    'th' => '$wd ${d.day}/${d.month}',
    'ko' => '${d.month}월 ${d.day}일 ($wd)',
    'ja' => '${d.month}月${d.day}日($wd)',
    'zh-hans' => '${d.month}月${d.day}日 $wd',
    _ => '$wd ${d.day} ${_monEn.split(' ')[d.month - 1]}',
  };
}
