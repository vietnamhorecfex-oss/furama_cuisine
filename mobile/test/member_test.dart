import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/l10n.dart';
import 'package:furama_dining/main.dart';
import 'package:furama_dining/member.dart';
import 'package:furama_dining/screens/member.dart';
import 'package:furama_dining/screens/sign_in.dart';
import 'package:furama_dining/state.dart';
import 'package:furama_dining/util.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flow_test.dart' show content;

/* The member card against a fake web: the shapes are the routes' own (app/api/app/member). */

Map<String, Object?> _tier(String id, String name, int min, String? gift) => {
  'id': id,
  'name': name,
  'minVisits': min,
  'giftVi': gift,
  'giftEn': gift,
  'giftDays': 90,
};
final _tiers = [
  _tier('hai-van', 'Hải Vân', 0, 'Một ly trà'),
  _tier('the-fan', 'The Fan', 3, 'Một ly vang'),
  _tier('taya', 'Tàya', 8, null),
];

Map<String, Object?> sampleCard(int visits) {
  final i = visits >= 8 ? 2 : (visits >= 3 ? 1 : 0);
  return {
    'id': '1',
    'code': '7K2M9QXATB3C',
    'name': 'Trần Minh',
    'email': 'minh@example.test',
    'phone': null,
    'since': '2026-10-01',
    'visits': visits,
    'tier': _tiers[i],
    'next': i == 2 ? null : _tiers[i + 1],
    'tiers': _tiers,
    'rewards': [
      if (visits >= 3)
        {
          'id': '9',
          'tierId': 'the-fan',
          'giftVi': 'Một ly vang',
          'giftEn': 'A glass of wine',
          'expiresOn': '2027-01-02',
          'redeemedOn': null,
          'expired': false,
        },
    ],
    'history': [
      for (var v = visits; v > 0; v--)
        {
          'id': '$v',
          'restaurantId': 'the-fan',
          'restaurantName': 'The Fan',
          'day': '2026-10-0$v',
        },
    ],
    'points': {
      'balance': visits * 20,
      'expiring': 12,
      'expiringOn': '2027-01-05',
      'bills': [
        _bill('2', 'Hura Izakaya', 43, revoked: false),
        _bill('1', 'Thai Siam Kitchen', 50, revoked: true),
      ],
    },
  };
}

Map<String, Object?> _bill(
  String id,
  String where,
  int points, {
  required bool revoked,
}) => {
  'id': id,
  'restaurantName': where,
  'day': '2026-12-1$id',
  'billNo': 'HD-$id',
  'billVnd': points * 10000,
  'points': points,
  'expiresOn': '2027-12-1$id',
  'revoked': revoked,
  'revocable': !revoked,
};

void main() {
  late int visits;
  late List<String> calls;
  late Map<String, Object?> sentProfile;
  late bool offline;
  late int cardStatus;

  final client = MockClient((req) async {
    http.Response json(int status, Object body) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), status);
    if (offline) {
      throw http.ClientException('offline');
    }
    if (req.url.path == '/api/app/content') {
      return json(200, {
        ...content,
        'members': {
          'channels': ['email'],
          'consent': 'Tôi đồng ý giữ thẻ.',
          'tiers': _tiers,
        },
      });
    }
    if (!req.url.path.startsWith('/api/app/member')) {
      return http.Response('{}', 404);
    }
    calls.add('${req.method} ${req.url.path.substring(15)}');
    final body = req.body.isEmpty ? const {} : jsonDecode(req.body) as Map;
    if (req.url.path.endsWith('/code')) return json(200, {'ok': true});
    if (req.url.path.endsWith('/session')) {
      if (req.method == 'DELETE') return json(200, {'ok': true});
      if (body['code'] != '123456') {
        return json(401, {'error': 'wrong_code'});
      }
      if (body['profile'] == null) {
        return json(409, {'error': 'profile_needed'});
      }
      sentProfile = (body['profile'] as Map).cast();
      return json(200, {'token': 'tok', 'card': sampleCard(visits)});
    }
    expect(req.headers['authorization'], 'Bearer tok');
    return cardStatus == 200
        ? json(200, sampleCard(visits))
        : json(cardStatus, {'error': 'signed_out'});
  });

  setUp(() {
    visits = 2;
    calls = [];
    sentProfile = {};
    offline = false;
    cardStatus = 200;
  });

  Future<void> open(WidgetTester tester, Map<String, Object> kept) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    SharedPreferences.setMockInitialValues({'welcomed': true, ...kept});
    app.tab = 0;
    app.content = null;
    await app.init();
    await tester.pumpWidget(const FuramaApp());
    await tester.pumpAndSettle();
  }

  testWidgets('joining, the code on the screen, and the desk’s scan', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await open(tester, {});
      await tester.tap(find.text('THẺ'));
      await tester.pumpAndSettle();
      expect(find.text('Từ 3 lượt'), findsOneWidget);
      await tester.tap(find.text('NHẬN THẺ'));
      await tester.pumpAndSettle();

      // An address that is none is stopped here.
      await tester.enterText(find.byType(TextFormField), 'minh');
      await tester.tap(find.text('GỬI MÃ'));
      await tester.pumpAndSettle();
      expect(find.text(t('err_email')), findsOneWidget);
      expect(calls, isEmpty);
      await tester.enterText(find.byType(TextFormField), 'minh@example.test');
      await tester.tap(find.text('GỬI MÃ'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '000000');
      await tester.tap(find.text('TIẾP TỤC'));
      await tester.pumpAndSettle();
      expect(find.text(t('err_code')), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '123456');
      await tester.tap(find.text('TIẾP TỤC'));
      await tester.pumpAndSettle();

      // A newcomer: the name, and the consent before anything is sent.
      await tester.enterText(find.byType(TextFormField).first, 'Trần Minh');
      final before = calls.length;
      await tester.tap(find.text('TẠO THẺ'));
      await tester.pumpAndSettle();
      expect(find.text(t('err_consent')), findsOneWidget);
      expect(calls.length, before);
      await tester.tap(find.text('Tôi đồng ý giữ thẻ.'));
      await tester.tap(find.text('TẠO THẺ'));
      await tester.pumpAndSettle();
      expect(sentProfile, {
        'name': 'Trần Minh',
        'phone': '',
        'consent': true,
        'consentVersion': '2026-10-03',
        'consentLocale': 'vi',
      });

      expect(find.text('Trần Minh'), findsOneWidget);
      expect(find.text('Còn 1 lượt nữa lên The Fan'), findsOneWidget);
      expect(find.text('40 điểm'), findsOneWidget);

      // The code stays up until the desk scans it; then the new tier and its gift are there by themselves.
      await tester.tap(find.text('MÃ CHECK-IN'));
      await tester.pumpAndSettle();
      expect(find.text('7K2M 9QXA TB3C'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('7K2M 9QXA TB3C'), findsOneWidget);
      visits = 3;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Chào mừng lên hạng\nThe Fan'), findsOneWidget);
      expect(find.text('Một ly vang'), findsOneWidget);
      // Answered: it asks no more.
      final asked = calls.length;
      await tester.pump(const Duration(seconds: 30));
      expect(calls.length, asked);
      await tester.tap(find.text('XEM THẺ'));
      await tester.pumpAndSettle();

      // Signing out leaves nothing of the guest on the phone.
      await tester.tap(find.text(t('card_more')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('ĐĂNG XUẤT'),
        300,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ĐĂNG XUẤT'));
      await tester.pumpAndSettle();
      expect(find.text('NHẬN THẺ'), findsOneWidget);
      expect(calls.last, 'DELETE /session');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().map(prefs.get).join().contains('Minh'), isFalse);
    }, () => client);
  });

  testWidgets(
    'the kept card opens without a network; a session ended elsewhere is forgotten',
    (tester) async {
      await http.runWithClient(() async {
        final kept = {
          'member_token': 'tok',
          'member_card': jsonEncode(sampleCard(8)),
        };
        offline = true;
        await open(tester, kept);
        expect(find.text('THỬ LẠI'), findsOneWidget);
        await tester.tap(find.text('MÃ CHECK-IN'));
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is QrPainter,
          ),
          findsOneWidget,
        );
        offline = false;
        cardStatus = 401;
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(member.signedIn, isFalse);
      }, () => client);
    },
  );

  testWidgets(
    'the card’s page lists the bills that earned points, not one staff took back',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester, {});
        await member.signIn('email', 'minh@example.test', '123456', {
          'name': 'Trần Minh',
          'phone': '',
        });
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(MaterialPageRoute<void>(builder: (_) => const MemberScreen()));
        await tester.pumpAndSettle();
        expect(find.text('40 điểm'), findsOneWidget);
        expect(
          find.text('12 điểm hết hạn từ ${shortDate('2027-01-05', 'vi')}'),
          findsOneWidget,
        );
        expect(
          find.text('+43 · ${shortDate('2026-12-12', 'vi')}'),
          findsOneWidget,
        );
        expect(find.text('Thai Siam Kitchen'), findsNothing);
        await member.signOut();
      }, () => client);
    },
  );

  for (final (code, _, _) in languages) {
    testWidgets('the card fits a small phone with large text: $code', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await http.runWithClient(() async {
        await open(tester, {'lang': code});
        await tester.binding.setSurfaceSize(const Size(320, 568));
        app.goTab(3);
        await tester.pumpAndSettle();
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        Future<void> show(Widget screen) async {
          nav.push(MaterialPageRoute<void>(builder: (_) => screen));
          await tester.pumpAndSettle();
          nav.pop();
          await tester.pumpAndSettle();
        }

        await show(const SignInScreen());
        visits = 3;
        await member.signIn('email', 'minh@example.test', '123456', {
          'name': 'Trần Minh',
          'phone': '',
        });
        await tester.pumpAndSettle();
        await show(const MemberScreen());
        await show(const CodeScreen());
        await show(const EditScreen());
        await member.signOut();
      }, () => client);
    });
  }

  test('every language has every word of the card', () {
    for (final (code, _, _) in languages) {
      expect(
        strings['en']!.keys.where((k) => !strings[code]!.containsKey(k)),
        isEmpty,
        reason: code,
      );
    }
  });
}
