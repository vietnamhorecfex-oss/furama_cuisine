import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/api.dart';
import 'package:furama_dining/day.dart';
import 'package:furama_dining/l10n.dart';
import 'package:furama_dining/main.dart';
import 'package:furama_dining/member.dart';
import 'package:furama_dining/screens/booking.dart';
import 'package:furama_dining/screens/chat.dart';
import 'package:furama_dining/screens/member.dart';
import 'package:furama_dining/screens/restaurant.dart';
import 'package:furama_dining/screens/sign_in.dart';
import 'package:furama_dining/state.dart';
import 'package:furama_dining/ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'member_test.dart' show sampleCard;

/*
 * Screenshots of every screen against the live web (API_BASE), for checking
 * the look against the mockup without an emulator. A request started inside
 * the test's fake clock never completes, so the API answers and the pictures
 * are fetched first with real I/O and then served from memory. Off by default
 * (it needs the network). Thai, Korean, Japanese and Chinese come from the
 * phone's fonts, so a shot in one of them needs a font file for it:
 *   SHOTS=C:/dir [SHOTS_LANG=th SHOTS_FONT=C:/NotoSansThai.ttf] flutter test test/screens_test.dart
 * With SHOTS_FILM=1 it writes the movement instead: film-0000.png, film-0001.png… at 25 frames a second.
 */

final _out = Platform.environment['SHOTS'];
final _lang = Platform.environment['SHOTS_LANG'] ?? 'vi';
final _sdkFonts =
    '${File(Platform.resolvedExecutable).parent.parent.parent.parent.path}/artifacts/material_fonts';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

final _root = GlobalKey();

/// Writes the current frame.
Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await _write(tester, name);
}

int _frame = 0;

/// Writes the next [ms] of movement.
Future<void> _film(WidgetTester tester, int ms) async {
  for (var at = 0; at < ms; at += 40) {
    await _write(tester, 'film-${'${_frame++}'.padLeft(4, '0')}', ratio: 1);
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// A guest's way through the app, filmed.
Future<void> _filmAll(WidgetTester tester) async {
  Future<void> drag(Finder what, Offset by) async {
    final finger = await tester.startGesture(tester.getCenter(what));
    for (var i = 0; i < 15; i++) {
      await finger.moveBy(by / 15);
      await _film(tester, 40);
    }
    await finger.up();
    await _film(tester, 600);
  }

  Finder page() => find.byType(Scrollable).hitTestable().first;

  await _film(tester, 2000);
  await tester.tap(find.text('English'));
  await _film(tester, 600);
  await tester.tap(find.text('Tiếng Việt'));
  await _film(tester, 600);
  await tester.ensureVisible(find.text(caps(t('start'))));
  await tester.tap(find.text(caps(t('start'))));
  await _film(tester, 1400);
  await _film(tester, 1000); // the sun climbs to this hour
  for (final by in [-300.0, -300.0, -300.0, 300.0]) {
    await drag(find.byType(PageView), Offset(by, 0)); // the day, by hand
  }
  await tester.tap(find.byType(ChatButton));
  await _film(tester, 1800);
  await tester.tap(find.text(t('chat_q_suggest')));
  await _film(tester, 1900);
  await tester.tap(
    find.widgetWithText(Choice, app.cuisines.first['label'] as String),
  );
  await _film(tester, 2400);
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await _film(tester, 700);
  await drag(page(), const Offset(0, -560));
  // A free table: one tap, and the day and the time are chosen.
  await tester.tap(find.text('19:00').hitTestable().first);
  await _film(tester, 2000);
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await _film(tester, 700);
  await tester.tap(_tab(1));
  await _film(tester, 900);
  await tester.tap(find.byType(RestaurantRow).hitTestable().first);
  await _film(tester, 1400);
  await drag(page(), const Offset(0, -260));
  await drag(page(), const Offset(0, 260));
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await _film(tester, 700);
  await tester.tap(_tab(3));
  await _film(tester, 900);
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  nav.push(
    MaterialPageRoute<void>(
      builder: (_) => const BookingScreen(restaurantId: 'taya-house'),
    ),
  );
  await _film(tester, 1200);
  await tester.tap(find.byIcon(Icons.add));
  await _film(tester, 500);
  nav.push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ConfirmedScreen({...app.bookings.first, 'status': 'confirmed'}),
    ),
  );
  await _film(tester, 2400);
}

Future<void> _write(
  WidgetTester tester,
  String name, {
  double ratio = 2,
}) async {
  await tester.runAsync(() async {
    final boundary =
        _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

/// The live answers, by path and query, and every picture they name decoded into the image cache.
Future<Map<String, String>> _prefetch() async {
  final answers = <String, String>{};
  Future<Json> get(String pathAndQuery) async {
    final body = utf8.decode(
      (await http.get(Uri.parse('$apiBase$pathAndQuery'))).bodyBytes,
    );
    answers[pathAndQuery] = body;
    return jsonDecode(body) as Json;
  }

  final media = <Object?>[];
  final c = await get('/api/app/content?lang=$_lang');
  for (final key in ['restaurants', 'destinations', 'cuisines', 'stories']) {
    media.addAll((c[key] as List).map((x) => (x as Json)['image']));
  }
  final detail = await get('/api/app/restaurant?slug=taya-house&lang=$_lang');
  media.add(detail['portrait']);
  media.addAll((detail['highlights'] as List).map((h) => (h as Json)['image']));
  final cal = await get('/api/availability?restaurant=taya-house&lang=$_lang');
  final open = (cal['days'] as List).cast<Json>().firstWhere(
    (d) => d['state'] == 'open',
  );
  await get(
    '/api/availability?restaurant=taya-house&date=${open['date']}&guests=2&lang=$_lang',
  );

  for (final r in (c['restaurants'] as List).cast<Json>()) {
    await get('/api/availability?restaurant=${r['id']}&lang=$_lang');
    await get(
      '/api/availability?restaurant=${r['id']}&date=${evening.date}&guests=2&lang=$_lang',
    );
  }
  app.content = c;
  media.addAll(moments.map((m) => {'url': '/assets/${m.photo}.jpg'}));
  app.content = null;

  imageCache.maximumSizeBytes = 1 << 30;
  for (final url in media.map(mediaUrl).whereType<String>().toSet()) {
    final done = Completer<void>();
    NetworkImage(url)
        .resolve(ImageConfiguration.empty)
        .addListener(
          ImageStreamListener(
            (_, _) => done.isCompleted ? null : done.complete(),
            onError: (_, _) => done.isCompleted ? null : done.complete(),
          ),
        );
    await done.future;
  }
  return answers;
}

/// A cell of the tab bar, by its place.
Finder _tab(int i) => find
    .descendant(
      of: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_TabBar'),
      matching: find.byType(InkWell),
    )
    .at(i);

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.drag(
    find.byType(Scrollable).hitTestable().first,
    Offset(0, -by),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('screens', (tester) async {
    HttpOverrides.global = null; // flutter_test answers every request with 400; these shots want the real web.
    await tester.runAsync(() async {
      await _font('BeVietnamPro', [
        for (final w in ['Regular', 'Medium', 'SemiBold'])
          'assets/fonts/BeVietnamPro-$w.ttf',
      ]);
      await _font('CrimsonPro', ['assets/fonts/CrimsonPro-Regular.ttf']);
      await _font('MaterialIcons', ['$_sdkFonts/materialicons-regular.otf']);
      if (Platform.environment['SHOTS_FONT'] case final file?) {
        await _font('sans-serif', [file]);
        await _font('serif', [file]);
      }
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({
      'lang': _lang,
      'bookings': [
        '{"reference":"FC-7K2M9QXA","status":"requested","date":"2030-01-10","time":"19:00","guests":2,"restaurantId":"taya-house","restaurantName":"Tàya House"}',
        '{"reference":"FC-3HD8W2PQ","status":"confirmed","date":"2026-01-10","time":"12:30","guests":4,"restaurantId":"pho-cuon","restaurantName":"Phố Cuốn"}',
      ],
    });
    final answers = (await tester.runAsync(_prefetch))!;
    final client = MockClient((req) async {
      final body = answers[req.url.toString().substring(apiBase.length)];
      return body == null
          ? http.Response('not prefetched', 404)
          : http.Response.bytes(utf8.encode(body), 200);
    });
    await http.runWithClient(() async {
      await app.init();
      await tester.pump();
      expect(app.loadError, isNull);

      await tester.pumpWidget(
        RepaintBoundary(key: _root, child: const FuramaApp()),
      );
      await tester.runAsync(() async {
        for (final name in ['welcome.webp', 'mark.webp']) {
          await precacheImage(
            AssetImage('assets/$name'),
            _root.currentContext!,
          );
        }
      });
      if (Platform.environment['SHOTS_FILM'] != null) {
        return _filmAll(tester);
      }
      await _shot(tester, '01-welcome');
      await tester.ensureVisible(find.text(caps(t('start'))));
      await tester.tap(find.text(caps(t('start'))));
      await tester.pumpAndSettle();
      await _shot(tester, '02-home-a');
      // The other hours of the day.
      final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
      final here = pages.page!.round();
      for (final (i, m) in moments.indexed) {
        pages.jumpToPage(i);
        await _shot(tester, '02-home-day-$i-${m.id}');
      }
      pages.jumpToPage(here);
      await tester.pumpAndSettle();
      await _scroll(tester, 600);
      await _shot(tester, '03-home-b');
      await tester.tap(find.text('19:00').hitTestable().first);
      await _shot(tester, '03-home-b-time');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await _scroll(tester, 700);
      await _shot(tester, '04-home-c');

      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      await _shot(tester, '05-explore');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      // The last restaurant: an outlet a guest can only look up (no booking, perhaps no phone).
      final outlet = app.restaurants.last;
      app.setFilters(dest: outlet['dest'] as String);
      await _shot(tester, '05-explore-outlets');
      nav.push(
        MaterialPageRoute<void>(builder: (_) => RestaurantScreen(outlet)),
      );
      await _shot(tester, '07-outlet');
      nav.pop();
      await tester.pumpAndSettle();
      app.setFilters();
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => RestaurantScreen(app.restaurant('taya-house')!),
        ),
      );
      await _shot(tester, '06-restaurant-a');
      await _scroll(tester, 600);
      await _shot(tester, '07-restaurant-b');
      nav.pop();

      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const BookingScreen(restaurantId: 'taya-house'),
        ),
      );
      await _shot(tester, '08-booking');
      final slot = find.byWidgetPredicate(
        (w) =>
            w is Choice &&
            w.onTap != null &&
            RegExp(r'^\d\d:\d\d$').hasMatch(w.label),
      );
      if (slot.evaluate().isNotEmpty) {
        await tester.ensureVisible(slot.first);
        await tester.tap(slot.first);
        await _shot(tester, '08-booking-b');
        await tester.tap(find.text(caps(t('continue'))));
        await tester.pumpAndSettle();
        await tester.tap(find.text(caps(t('send'))));
        await tester.pump();
        await _shot(tester, '09-contact-errors');
      }
      nav.popUntil((r) => r.isFirst);

      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmedScreen(app.bookings.first),
        ),
      );
      await _shot(tester, '10-confirmed');
      nav.pop();
      await tester.pumpAndSettle();

      await tester.tap(_tab(4));
      await tester.pumpAndSettle();
      await _shot(tester, '11-mine');
      await tester.tap(_tab(3));
      await tester.pumpAndSettle();
      await _shot(tester, '12-news');

      await tester.tap(find.text(t('stories')).first);
      await _shot(tester, '13-stories');

      // The member card, when the web at API_BASE has the programme on; a made-up member.
      if (app.members != null) {
        Future<void> page(String name, Widget screen) async {
          nav.push(MaterialPageRoute<void>(builder: (_) => screen));
          await _shot(tester, name);
        }

        Future<void> card(int visits) async {
          member.card = sampleCard(visits);
          // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
          member.notifyListeners();
          app.goTab(3);
          await tester.pumpAndSettle();
        }

        await tester.tap(_tab(4));
        await _shot(tester, '20-card-join');
        await page('21-card-sign-in', const SignInScreen());
        nav.pop();
        for (final visits in [2, 5, 8]) {
          await card(visits);
          await _shot(tester, '22-card-$visits');
        }
        await page('23-card-details', const MemberScreen());
        nav.pop();
        await card(2);
        await page('24-card-code', const CodeScreen());
        await card(3);
        await _shot(tester, '25-card-scanned');
        nav.pop();
        await tester.pumpAndSettle();
      }

      await tester.tap(_tab(0));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ChatButton));
      await _shot(tester, '15-chat');
      await tester.tap(find.text(t('chat_q_suggest')));
      await tester.pump(const Duration(seconds: 1));
      await _shot(tester, '16-chat-taste');
      await tester.tap(
        find.widgetWithText(Choice, app.cuisines.first['label'] as String),
      );
      await tester.pump(const Duration(seconds: 1));
      await _shot(tester, '17-chat-answer');
      nav.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LangMenu));
      await _shot(tester, '14-languages');
    }, () => client);
  }, skip: _out == null);
}
