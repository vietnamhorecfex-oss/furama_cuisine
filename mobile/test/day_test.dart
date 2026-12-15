import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/day.dart';
import 'package:furama_dining/l10n.dart';
import 'package:furama_dining/screens/day.dart';
import 'package:furama_dining/state.dart';

import 'flow_test.dart' as flow;

void main() {
  final clock = danang;
  setUp(() {
    app.lang = 'vi';
    app.content = {
      ...flow.content,
      'restaurants': [
        for (final id in [
          'v-senses-cafe',
          'taya-house',
          'don-ciprianis',
          'hai-van-lounge',
          'hura-izakaya',
          'the-fan',
          'cafe-indochine',
        ])
          {'id': id, 'name': id},
      ],
    };
  });
  tearDown(() => danang = clock);

  test('it opens on what is on at this hour, or on what comes next', () {
    for (final (hour, id) in [
      (0.5, 'noodles'), // the night: the morning is next
      (6.5, 'noodles'),
      (12.0, 'pizza'),
      (14.0, 'noodles'), // the pizza has just ended
      (15.0, 'tea'),
      (18.0, 'steak'),
      (19.0, 'buffet'),
      (21.99, 'buffet'),
      (23.5, 'jazz'),
    ]) {
      expect(moments[momentAt(moments, hour)].id, id, reason: '$hour');
    }
  });

  test('each says when, seen from this hour', () {
    final buffet = moments.firstWhere((m) => m.id == 'buffet');
    expect(buffet.when(12), 'Hôm nay, từ 18:30');
    expect(buffet.when(18.5), 'Đang phục vụ · đến 22:00');
    expect(buffet.when(22), 'Ngày mai, từ 18:30');
    // Open since the morning, but it is the evening it is for.
    expect(moments.last.when(12), 'Tối nay · mở đến 00:00');
    expect(moments.last.when(23), 'Đang phục vụ · đến 00:00');
  });

  test('a restaurant taken off the site takes its moment with it', () {
    app.content = flow.content;
    expect([for (final m in moments) m.id], ['class', 'steak']);
  });

  test('from eight in the evening the tables are tomorrow’s', () {
    danang = () => DateTime.utc(2026, 12, 31, 19, 59);
    expect(evening, (date: '2026-12-31', tomorrow: false));
    danang = () => DateTime.utc(2026, 12, 31, 20);
    expect(evening, (date: '2027-01-01', tomorrow: true));
  });

  test('the evening’s times: free ones from five, full hours first', () {
    Map<String, Object?> day(
      Map<String, bool> slots, {
      bool closed = false,
    }) => {
      'periods': [
        {
          'closed': closed,
          'slots': [
            for (final s in slots.entries) {'time': s.key, 'bookable': s.value},
          ],
        },
      ],
    };
    expect(
      eveningTimes(
        day({
          '12:00': true,
          '17:30': true,
          '18:00': false,
          '19:00': true,
          '20:00': true,
          '21:00': true,
        }),
      ),
      ['19:00', '20:00', '21:00'],
    );
    expect(eveningTimes(day({'18:30': true, '19:00': true})), [
      '18:30',
      '19:00',
    ]);
    expect(eveningTimes(day({'19:00': true}, closed: true)), isEmpty);
  });

  // An overflow is an error in a test.
  for (final (name, size) in [
    ('a small phone', const Size(320, 568)),
    ('a phone on its side', const Size(780, 360)),
  ]) {
    testWidgets('every hour fits $name with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final (code, _, _) in languages) {
        app.lang = code;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(children: [DayHead(moments, key: ValueKey(code))]),
            ),
          ),
        );
        final pages = tester
            .widget<PageView>(find.byType(PageView))
            .controller!;
        for (var i = 0; i < moments.length; i++) {
          pages.jumpToPage(i);
          await tester.pumpAndSettle();
        }
      }
    });
  }
}
