import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/l10n.dart';
import 'package:furama_dining/util.dart';

void main() {
  test('fold drops Vietnamese marks and đ, as the web search does', () {
    expect(fold('Phố Cuốn ĐÀ NẴNG'), 'pho cuon da nang');
    expect(fold('Ẩm thực Ý · Trúc Lâm'), 'am thuc y · truc lam');
    expect(fold('Café Indochine'), 'cafe indochine');
  });

  test('the form checks match lib/booking.ts validate', () {
    expect(validName(' A '), isFalse);
    expect(validName('An'), isTrue);
    expect(validPhone('0905 000'), isFalse);
    expect(validPhone('+84 905 000 000'), isTrue);
    expect(validEmail(''), isTrue);
    expect(validEmail('an@example'), isFalse);
    expect(validEmail(' an@example.com '), isTrue);
  });

  test('fill leaves an unknown placeholder showing', () {
    expect(
      fill('Over {max}, call {phone} {x}', {'max': 10, 'phone': '0236'}),
      'Over 10, call 0236 {x}',
    );
  });

  test('mealGroups merges services of one meal, as the web does', () {
    final groups = mealGroups([
      {
        'meal': 'Lunch',
        'closed': false,
        'slots': [
          {'time': '14:00', 'bookable': true},
        ],
      },
      {
        'meal': 'Lunch',
        'closed': false,
        'slots': [
          {'time': '11:00', 'bookable': true},
        ],
      },
      {
        'meal': 'Dinner',
        'closed': true,
        'reason': 'Private event',
        'slots': [],
      },
      {'meal': 'Dinner', 'closed': true, 'reason': 'Other', 'slots': []},
    ]);
    expect(groups.map((g) => g['meal']), ['Lunch', 'Dinner']);
    expect((groups[0]['slots'] as List).map((s) => s['time']), [
      '11:00',
      '14:00',
    ]);
    expect(groups[0].containsKey('reason'), isFalse);
    expect(groups[1], {
      'meal': 'Dinner',
      'closed': true,
      'slots': [],
      'reason': 'Private event',
    });
  });

  test('dates read as the guest says them', () {
    expect(shortDate('2026-10-02', 'vi'), 'T6, 2/10');
    expect(shortDate('2026-10-02', 'en'), 'Fri 2 Oct');
    expect(shortDate('2026-10-02', 'th'), 'ศ. 2/10');
    expect(shortDate('2026-10-02', 'ko'), '10월 2일 (금)');
    expect(shortDate('2026-10-02', 'ja'), '10月2日(金)');
    expect(shortDate('2026-10-02', 'zh-hans'), '10月2日 周五');
  });

  test('every language has every word, with the same placeholders', () {
    Set<String?> holes(String s) =>
        RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]).toSet();
    final en = strings['en']!;
    expect(strings.keys, languages.map((l) => l.$1));
    for (final MapEntry(key: lang, value: words) in strings.entries) {
      expect(words.keys.toSet(), en.keys.toSet(), reason: lang);
      for (final k in en.keys) {
        expect(words[k]!.trim(), isNotEmpty, reason: '$lang $k');
        expect(holes(words[k]!), holes(en[k]!), reason: '$lang $k');
      }
    }
  });
}
