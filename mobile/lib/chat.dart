import 'package:flutter/foundation.dart';

import 'api.dart';
import 'l10n.dart';
import 'state.dart';
import 'util.dart';

/*
 * The dining assistant. A typed question goes to the web's assistant
 * (POST /api/app/chat); when that is off, unreachable or over its limit, and
 * for the suggested questions, the phone answers from the content it already
 * holds. It never books: a card opens the restaurant or the booking screen.
 * The conversation lives until the app closes and is stored nowhere.
 */

/// A question offered under an answer: what it says, and what it asks.
typedef Ask = ({String label, Topic? topic, String? cuisine});

class Message {
  const Message.guest(this.text)
    : mine = true,
      restaurants = const [],
      asks = const [],
      phone = null;
  const Message(
    this.text, {
    this.restaurants = const [],
    this.asks = const [],
    this.phone,
  }) : mine = false;
  final bool mine;
  final String text;
  final List<Json> restaurants;
  final List<Ask> asks;

  /// A number to call: {tel, display}.
  final Json? phone;
}

enum Topic { book, change, offers, events, suggest, hours, contact, allergy }

/// What a guest may type, folded (no marks), whole words; Thai and Han/Kana/Hangul as they are.
/// The order is the order they are looked for: "cancel my booking" is a change, not a booking.
const _words = {
  Topic.allergy: 'di ung|allergy|allergic|allergies|halal|an chay|chay|vegan|vegetarian|แพ้อาหาร|มังสวิรัติ|알레르기|채식|アレルギー|ベジタリアン|过敏|素食',
  Topic.change: 'huy|huy ban|doi ban|doi gio|doi ngay|doi lich|cancel|cancellation|change|reschedule|ยกเลิก|เปลี่ยน|취소|변경|キャンセル|変更|取消|更改',
  Topic.events: 'tiec|su kien|sinh nhat|dam cuoi|event|events|party|wedding|birthday|private|งานเลี้ยง|วันเกิด|이벤트|파티|생일|パーティー|イベント|誕生日|活动|宴会|生日',
  Topic.offers: 'uu dai|khuyen mai|giam gia|offer|offers|deal|deals|promotion|promotions|discount|โปรโมชั่น|ส่วนลด|할인|프로모션|혜택|特典|割引|キャンペーン|优惠|折扣',
  Topic.hours: 'may gio|gio mo cua|mo cua|dong cua|open|opening|hours|close|เปิดกี่โมง|เวลาเปิด|영업시간|몇 시|営業時間|何時|营业时间|几点',
  Topic.book: 'dat ban|dat cho|dat truoc|book|booking|reserve|reservation|table|จอง|예약|予約|预订|订位|订座',
  Topic.suggest: 'goi y|an gi|mon gi|am thuc|nha hang nao|o dau ngon|recommend|suggest|suggestion|cuisine|cuisines|what to eat|แนะนำ|추천|おすすめ|推荐',
  Topic.contact: 'dien thoai|so may|hotline|goi|lien he|dia chi|o dau|phone|call|contact|address|where|โทร|ที่อยู่|전화|주소|電話|住所|电话|地址',
};

/// By the cuisine's id in the CMS; a cuisine not listed here is found by its label.
const _cuisines = {
  'vietnamese': 'mon viet|do viet|com viet|viet nam|vietnamese|an pho|bun|เวียดนาม|베트남|ベトナム|越南',
  'italian':
      'mon y|do y|mi y|italian|italy|pizza|pasta|อิตาเลียน|이탈리아|イタリア|意大利',
  'thai': 'thai|thai lan|tom yum|อาหารไทย|태국|タイ料理|泰国|泰式',
  'japanese': 'mon nhat|do nhat|nhat ban|japanese|sushi|sashimi|izakaya|sake|ญี่ปุ่น|일본|일식|日本料理|和食|寿司|日本菜|日料',
  'steak-grill':
      'steak|bit tet|do nuong|mon nuong|grill|bbq|สเต็ก|스테이크|ステーキ|牛排',
  'hotpot': 'an lau|mon lau|lau bo|hotpot|hot pot|หม้อไฟ|훠궈|전골|火鍋|鍋|火锅',
  'international': 'buffet|hai san|seafood|quoc te|international|บุฟเฟต์|อาหารทะเล|뷔페|해산물|ビュッフェ|海鮮|自助餐|海鲜',
  'cafe-lounge': 'ca phe|cafe|coffee|cocktail|cocktails|jazz|lounge|bar|กาแฟ|커피|카페|コーヒー|カフェ|咖啡',
};

/// By the destination's id; its whole name is found too.
const _places = {
  'resort': 'resort|gan bien|bo bien|beach|ริมทะเล|해변|ビーチ|海边',
  'dining-house': 'dining house|an thuong',
  'mm': 'mega market|mm|supercenter',
  'saigon':
      'sai gon|saigon|hcm|tphcm|tp hcm|ho chi minh|โฮจิมินห์|호치민|ホーチミン|胡志明|西贡',
};

/// Words of a restaurant's name that say nothing by themselves.
final _plainWords = 'the house bar cafe restaurant kitchen lounge food village beef hotpot steakhouse thai izakaya pho cuon don hai van chao shan v'
    .split(' ')
    .toSet();

final _hangulHanThai = RegExp(r'[^\x00-ɏḀ-ỿ]');

String _clean(String s) =>
    ' ${fold(s).replaceAll(RegExp("['’]"), '').replaceAll(RegExp(r'[\x00-\x2f\x3a-\x60\x7b-\x7f·–—]+'), ' ').trim()} ';

bool _says(String question, String words) => words
    .split('|')
    .any(
      (w) => _hangulHanThai.hasMatch(w)
          ? question.contains(w)
          : question.contains(' $w '),
    );

/// The restaurants a question names: the brand's words together ("pho cuon"), or one that is the brand's own ("taya").
List<Json> _named(String question) => [
  for (final r in app.restaurants)
    if (_isNamed(
      question,
      _clean((r['name'] as String).split(RegExp(' [-·] ')).first),
    ))
      r,
];

bool _isNamed(String question, String brand) {
  final words = brand.trim().split(' ');
  final own = words.where((w) => !_plainWords.contains(w)).toList();
  return question.contains(brand) ||
      (words.length > 1 &&
          own.isEmpty &&
          question.contains(' ${words.take(2).join(' ')} ')) ||
      own.any(
        (w) =>
            question.contains(' $w ') ||
            (w.endsWith('s') &&
                question.contains(' ${w.substring(0, w.length - 1)} ')),
      );
}

List<Ask> get _openers => [
  (label: t('chat_q_suggest'), topic: Topic.suggest, cuisine: null),
  (label: t('chat_q_book'), topic: Topic.book, cuisine: null),
  if (app.offers.isNotEmpty)
    (label: t('chat_q_offers'), topic: Topic.offers, cuisine: null),
  if (app.experiences.isNotEmpty)
    (label: t('chat_q_events'), topic: Topic.events, cuisine: null),
  (label: t('chat_q_change'), topic: Topic.change, cuisine: null),
];

Message get greeting => Message(t('chat_hello'), asks: _openers);

Json? get _desk => app.destinations
    .map((d) => d['phone'] as Json?)
    .whereType<Json>()
    .firstOrNull;

const _most = 4;

Message _list(List<Json> found) => switch (found.length) {
  0 => Message(t('chat_none'), asks: _openers),
  1 => _about(found.single),
  final n => Message(
    t(n > _most ? 'chat_some' : 'chat_found', {'n': n, 'shown': _most}),
    restaurants: found.take(_most).toList(),
  ),
};

Message _about(Json r) {
  final dest = app.destination(r['dest'] as String?);
  final address = dest?['address'] as String?;
  final meals = (r['meals'] as List? ?? const [])
      .map((m) => t('meal_$m'))
      .join(', ');
  return Message(
    [
      '${r['name']}: ${r['type']}.',
      if (dest?['name'] != null) [dest!['name'], ?address].join(', '),
      if (meals.isNotEmpty) t('chat_meals', {'meals': meals}),
    ].join('\n'),
    restaurants: [r],
    phone: (r['phone'] ?? dest?['phone']) as Json?,
  );
}

Message _topic(Topic topic, List<Json> named) => switch (topic) {
  Topic.book => Message(
    t('chat_book'),
    restaurants: app.restaurants
        .where((r) => r['bookingEnabled'] == true)
        .take(3)
        .toList(),
  ),
  Topic.change => Message(
    t('change_call'),
    phone: (named.firstOrNull?['phone'] as Json?) ?? _desk,
  ),
  Topic.offers => _offers(named),
  Topic.events => Message(
    [
      t('chat_events'),
      for (final e in app.experiences) '${e['title']}: ${e['blurb']}',
    ].join('\n'),
    phone: _desk,
  ),
  Topic.suggest => Message(
    t('chat_taste'),
    asks: [
      for (final c in app.cuisines)
        (label: c['label'] as String, topic: null, cuisine: c['id'] as String),
    ],
  ),
  Topic.hours => Message(
    t('chat_hours'),
    restaurants: named.take(_most).toList(),
    phone: (named.firstOrNull?['phone'] as Json?) ?? _desk,
  ),
  Topic.contact => Message(t('chat_contact'), phone: _desk),
  Topic.allergy => Message(
    t('chat_allergy'),
    restaurants: named.take(_most).toList(),
    phone: (named.firstOrNull?['phone'] as Json?) ?? _desk,
  ),
};

Message _offers(List<Json> named) {
  final ids = {for (final r in named) r['id']};
  final found = app.offers
      .where((o) => ids.isEmpty || ids.contains(o['restaurantId']))
      .take(3)
      .toList();
  if (found.isEmpty) return Message(t('chat_no_offers'), phone: _desk);
  return Message(
    found.map((o) => '${o['title']}\n${o['detail']}').join('\n\n'),
    restaurants: {
      for (final o in found) ?app.restaurant(o['restaurantId'] as String?),
    }.toList(),
  );
}

List<Json> _serving(String cuisine) => app.restaurants
    .where((r) => (r['cuisines'] as List).contains(cuisine))
    .toList();

/// The phone's own answer, from the content it holds.
Message answer(String asked) {
  final q = _clean(asked);
  final named = _named(q);
  final topic = _words.entries
      .where((e) => _says(q, e.value))
      .map((e) => e.key)
      .firstOrNull;
  const first = {
    Topic.allergy,
    Topic.change,
    Topic.events,
    Topic.offers,
    Topic.hours,
  };
  if (topic != null && first.contains(topic)) return _topic(topic, named);
  if (named.isNotEmpty) return _list(named);

  bool hit(Json x, Map<String, String> known, String? label) =>
      _says(q, known[x['id']] ?? '\u0000') ||
      (label != null && label.length > 2 && q.contains(_clean(label)));
  final cuisines = {
    for (final c in app.cuisines)
      if (hit(c, _cuisines, c['label'] as String?)) c['id'],
  };
  final places = {
    for (final d in app.destinations)
      if (hit(d, _places, d['name'] as String?)) d['id'],
  };
  if (cuisines.isNotEmpty || places.isNotEmpty) {
    return _list([
      for (final r in app.restaurants)
        if ((cuisines.isEmpty ||
                (r['cuisines'] as List).any(cuisines.contains)) &&
            (places.isEmpty || places.contains(r['dest'])))
          r,
    ]);
  }
  if (topic != null) return _topic(topic, named);
  if (_says(
    q,
    'xin chao|chao|chao ban|hello|hi|hey|cam on|thanks|thank you|สวัสดี|ขอบคุณ|안녕|감사|こんにちは|ありがとう|你好|谢谢',
  )) {
    return greeting;
  }
  return Message(t('chat_unknown'), phone: _desk, asks: _openers);
}

class Chat extends ChangeNotifier {
  final messages = <Message>[];
  bool thinking = false;
  bool _webOff = false; // the web said it has no assistant: not asked again

  /// A suggested question: the phone knows the answer.
  void pick(Ask ask) => _reply(ask.label, () async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return ask.topic != null
        ? _topic(ask.topic!, const [])
        : _list(_serving(ask.cuisine!));
  });

  void ask(String text) => _reply(text, () async {
    final turns = [
      for (final m in messages)
        {'from': m.mine ? 'guest' : 'assistant', 'text': m.text},
    ];
    if (!_webOff) {
      try {
        final said = await askAssistant(
          app.lang,
          turns.sublist(turns.length > 11 ? turns.length - 11 : 0),
        );
        return Message(
          said['reply'] as String,
          restaurants: (said['restaurants'] as List)
              .map((id) => app.restaurant(id as String))
              .whereType<Json>()
              .toList(),
        );
      } on ApiError catch (e) {
        _webOff = e.status == 404 || e.code == 'ai_off';
      } catch (_) {
        // No connection, or an answer that is not one: the phone answers.
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return answer(text);
  });

  Future<void> _reply(String asked, Future<Message> Function() find) async {
    if (thinking) return;
    messages.add(Message.guest(asked));
    thinking = true;
    notifyListeners();
    messages.add(await find());
    thinking = false;
    notifyListeners();
  }
}

final chat = Chat();
