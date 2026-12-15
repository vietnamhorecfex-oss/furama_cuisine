import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/day.dart';
import 'package:furama_dining/main.dart';
import 'package:furama_dining/state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/* The guest's whole path against a fake web: the shapes are the routes' own (app/api/app/content, app/api/availability, app/api/reservations). */

final content = {
  'locale': 'vi',
  'restaurants': [
    {
      'id': 'taya-house',
      'slug': 'taya-house',
      'hasDetailPage': false,
      'name': 'Tàya House',
      'type': 'Nhà hàng Nhật',
      'cuisines': ['japanese'],
      'dest': 'resort',
      'meals': ['Dinner'],
      'bookingEnabled': true,
      'image': null,
      'phone': {'tel': '+842363847333', 'display': '0236 3847 333'},
      'search': 'taya house nha hang nhat',
    },
    {
      'id': 'the-fan',
      'slug': 'the-fan',
      'hasDetailPage': false,
      'name': 'The Fan',
      'type': 'Bar',
      'cuisines': [],
      'dest': 'resort',
      'meals': ['Drinks'],
      'bookingEnabled': false,
      'image': null,
      'phone': null,
      'search': 'the fan bar',
    },
  ],
  'destinations': [
    {
      'id': 'resort',
      'kind': 'venue',
      'name': 'Furama Resort',
      'cardTitle': ['Furama', 'Resort'],
      'cardBlurb': ['Bãi biển', 'Đà Nẵng'],
      'image': null,
      'address': null,
      'phone': null,
      'map': 'https://maps.example/r',
      'website': null,
      'showInFooter': true,
    },
    {
      'id': 'future',
      'kind': 'teaser',
      'name': null,
      'cardTitle': ['Sắp', 'ra mắt'],
      'cardBlurb': ['', ''],
      'image': null,
      'address': null,
      'phone': null,
      'map': null,
      'website': null,
      'showInFooter': false,
    },
  ],
  'cuisines': [
    {'id': 'japanese', 'label': 'Nhật Bản', 'image': null},
  ],
  'offers': [
    {
      'id': 7,
      'restaurantId': 'taya-house',
      'venue': 'Tàya House',
      'title': 'Đêm Sushi',
      'detail': '888.000++ · 18:30–22:00',
    },
  ],
  'stories': [
    {
      'id': 1,
      'image': null,
      'kicker': 'Tin · 9/9',
      'title': 'Một câu chuyện',
      'href': '/vi/news/x',
    },
  ],
  'experiences': [],
  'errors': {
    'unknown': 'Đã có lỗi.',
    'full': 'Khung giờ này vừa hết chỗ.',
    'network': 'Không kết nối được, gọi {phone}.',
    'consent_required': 'Vui lòng đồng ý.',
  },
  'errorParams': {
    'max': '12',
    'limit': '3',
    'phone': '+84 236 3847 333',
    'restaurant': '',
  },
  'policy': {
    'version': '2026-10-03',
    'locale': 'vi',
    'notice': 'Chúng tôi dùng thông tin của bạn để đặt bàn.',
    'consent': 'Tôi đồng ý.',
  },
};

final calendar = {
  'restaurant': 'taya-house',
  'today': '2026-10-02',
  'now': '2026-10-01T18:00:00.000Z',
  'maxParty': 10,
  'groupPhone': {'display': '+84 236 651 9999', 'tel': '+842366519999'},
  'days': [
    {'date': '2026-10-02', 'state': 'closed', 'reason': 'Bảo trì'},
    {'date': '2026-10-03', 'state': 'open'},
    {'date': '2026-10-04', 'state': 'full'},
  ],
};

Map<String, Object?> day(String date) => {
  'restaurant': 'taya-house',
  'today': '2026-10-02',
  'now': '2026-10-01T18:00:00.000Z',
  'date': date,
  'state': 'open',
  'maxParty': 10,
  'leadMinutes': 30,
  'sameDayCutoff': null,
  'periods': [
    {
      'meal': 'Dinner',
      'closed': false,
      'slots': [
        {'time': '18:00', 'left': 0, 'bookable': false, 'block': 'full'},
        {'time': '19:00', 'left': 12, 'bookable': true},
      ],
    },
  ],
};

void main() {
  testWidgets('home → reserve → details → confirmed → my bookings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final clock = danang;
    danang = () => DateTime.utc(2026, 10, 3, 9);
    addTearDown(() => danang = clock);
    SharedPreferences.setMockInitialValues({'welcomed': true});
    final posts = <Map<String, dynamic>>[];
    final asked = <String>[];
    var postAnswer = <String, Object?>{'ok': false, 'code': 'full'};

    final client = MockClient((req) async {
      Object? body;
      if (req.url.path == '/api/app/content') {
        asked.add(req.url.queryParameters['lang']!);
        body = content;
      }
      if (req.url.path == '/api/availability') {
        body = req.url.queryParameters['date'] == null
            ? calendar
            : day(req.url.queryParameters['date']!);
      }
      if (req.url.path == '/api/reservations') {
        posts.add(jsonDecode(req.body) as Map<String, dynamic>);
        body = postAnswer;
      }
      return body == null
          ? http.Response('not found', 404)
          : http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });

    await http.runWithClient(() async {
      await app.init();
      await tester.pumpWidget(const FuramaApp());
      await tester.pumpAndSettle();

      // Home at nine in the morning: what comes next, its line the CMS offer's.
      expect(find.text('Hằng ngày lúc 11:00 · 14:00'), findsOneWidget);
      expect(find.textContaining('888.000++ · 18:30–22:00'), findsOneWidget);

      // A table free this evening: one tap, and the day and the time are chosen.
      await tester.scrollUntilVisible(
        find.text('19:00'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // Out from under the bar.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.text('Tối nay còn bàn'), findsOneWidget);
      expect(find.text('18:00'), findsNothing); // full
      await tester.tap(find.text('19:00'));
      await tester.pumpAndSettle();
      expect(find.text('BƯỚC 1/2'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNotNull,
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      // The offer opens the booking at its restaurant; the closed day is skipped for the first open one.
      await tester.tap(find.text('ƯU ĐÃI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đêm Sushi'));
      await tester.pumpAndSettle();
      expect(find.text('BƯỚC 1/2'), findsOneWidget);
      expect(find.text('Nghỉ'), findsOneWidget);

      // The full sitting cannot be picked; Continue waits for a time.
      await tester.tap(find.text('18:00'));
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      await tester.tap(find.text('19:00'));
      await tester.pump();
      await tester.tap(find.text('TIẾP TỤC'));
      await tester.pumpAndSettle();

      // Details: the form's own checks, then the consent, then the server's answer in its copy.
      await tester.tap(find.text('GỬI ĐẶT BÀN'));
      await tester.pump();
      expect(find.text('Nhập ít nhất 2 ký tự.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Nguyễn Minh Anh',
      );
      await tester.enterText(find.byType(TextFormField).at(1), '0905 000 000');
      await tester.tap(find.text('GỬI ĐẶT BÀN'));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng đồng ý.'), findsOneWidget);
      expect(posts, isEmpty);

      // The consent box is below the fold: the refusal brought it into view.
      await tester.tap(find.text('Tôi đồng ý.'));
      await tester.tap(find.text('GỬI ĐẶT BÀN'));
      await tester.pumpAndSettle();
      expect(find.text('Khung giờ này vừa hết chỗ.'), findsOneWidget);
      expect(posts.single, {
        'restaurant': 'taya-house',
        'date': '2026-10-03',
        'time': '19:00',
        'guests': 2,
        'name': 'Nguyễn Minh Anh',
        'phone': '0905 000 000',
        'email': '',
        'note': '',
        'locale': 'vi',
        'consent': true,
        'consentVersion': '2026-10-03',
        'consentLocale': 'vi',
        'honeypot': '',
        'offerId': 7,
      });

      postAnswer = {
        'ok': true,
        'data': {
          'reference': 'FC-7K2M9QXA',
          'date': '2026-10-03',
          'status': 'requested',
        },
      };
      await tester.tap(find.text('GỬI ĐẶT BÀN'));
      await tester.pumpAndSettle();
      expect(find.text('Đã nhận yêu cầu đặt bàn'), findsOneWidget);
      expect(find.text('FC-7K2M9QXA'), findsOneWidget);

      // Back home, the booking is in My bookings, and nothing personal was stored.
      await tester.tap(find.text('VỀ TRANG CHỦ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CỦA TÔI'));
      await tester.pumpAndSettle();
      expect(find.text('FC-7K2M9QXA'), findsOneWidget);
      final stored = (await SharedPreferences.getInstance())
          .getStringList('bookings')!
          .single;
      expect(stored.contains('0905'), isFalse);
      expect(stored.contains('Minh Anh'), isFalse);

      // Explore: the accent-free search finds the restaurant.
      await tester.tap(find.text('NHÀ HÀNG').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'nhà hàng nhat');
      await tester.pump();
      expect(find.text('The Fan'), findsNothing);
      expect(find.text('Tàya House'), findsWidgets);

      // The language menu: the app's words change, the content is asked for again, the choice is kept.
      await tester.tap(find.text('HÔM NAY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ไทย'));
      await tester.pumpAndSettle();
      expect(find.text('วันนี้'), findsOneWidget);
      expect(asked, ['vi', 'th']);
      expect((await SharedPreferences.getInstance()).getString('lang'), 'th');
    }, () => client);
  });
}
