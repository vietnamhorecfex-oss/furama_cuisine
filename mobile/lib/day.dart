import 'api.dart';
import 'l10n.dart';
import 'state.dart';

/*
 * A day at Furama: what is worth coming for at each hour, and the tables
 * still free this evening. The hours are the restaurants' own (read December
 * 2026: furamavietnam.com/culinary, furamadining.com); a price or an offer's
 * hours come from the CMS offer.
 * shortcut: the moments live in the app, so a changed hour needs a release; move them to the CMS when staff must edit them.
 */

/// The wall clock in Đà Nẵng, wherever the phone is. A test sets its own.
DateTime Function() danang = () =>
    DateTime.now().toUtc().add(const Duration(hours: 7));

double hourOf(DateTime at) => at.hour + at.minute / 60;

/// 18.5 → "18:30", 24 → "00:00".
String clockText(double hour) {
  String two(num n) => '$n'.padLeft(2, '0');
  return '${two(hour.floor() % 24)}:${two(((hour % 1) * 60).round())}';
}

class Moment {
  const Moment(
    this.id,
    this.restaurantId,
    this.photo,
    this.start,
    this.end, {
    this.offer = false,
    this.sessions = false,
    double? at,
  }) : at = at ?? start;
  final String id;
  final String restaurantId;
  final String photo;
  final double start;
  final double end;

  /// The hour it is the place to be, when that is not the hour it opens.
  final double at;

  /// Its line is the restaurant's offer, as the CMS writes it.
  final bool offer;

  /// It starts at [start] and again at [end]; it is not open in between.
  final bool sessions;

  Json get restaurant => app.restaurant(restaurantId)!;
  Json? get _offer => offer
      ? app.offers.where((o) => o['restaurantId'] == restaurantId).firstOrNull
      : null;
  int? get offerId => _offer?['id'] as int?;
  String get title => t('day_${id}_t');
  String get detail => (_offer?['detail'] as String?) ?? t('day_${id}_d');
  bool isOn(double hour) => !sessions && hour >= start && hour < end;

  String when(double hour) {
    if (sessions) {
      return t('day_at', {'times': '${clockText(start)} · ${clockText(end)}'});
    }
    if (isOn(hour)) {
      return t(hour < at ? 'day_tonight' : 'day_now', {'end': clockText(end)});
    }
    return t(hour < start ? 'day_from' : 'day_next', {
      'start': clockText(start),
    });
  }
}

const _all = [
  Moment('noodles', 'v-senses-cafe', 'r-v-senses-cafe-heritage-house', 6.5, 21),
  Moment(
    'class',
    'taya-house',
    'taya-class',
    11,
    14,
    offer: true,
    sessions: true,
  ),
  Moment('pizza', 'don-ciprianis', 'r-don-ciprianis', 11.5, 14),
  Moment(
    'tea',
    'hai-van-lounge',
    'r-hai-van-lounge-bar',
    14.5,
    17,
    offer: true,
  ),
  Moment('robata', 'hura-izakaya', 'r-hura-izakaya-dining-house', 16, 23),
  Moment('steak', 'the-fan', 'story-the-fan-journey', 10, 22.5, at: 18),
  Moment(
    'buffet',
    'cafe-indochine',
    'chef-cafe-indochine-teppanyaki',
    18.5,
    22,
    offer: true,
  ),
  Moment('jazz', 'hai-van-lounge', 'heritage-resort-lobby-dusk', 8, 24, at: 22),
];

/// Those whose restaurant the site shows today.
List<Moment> get moments => [
  for (final m in _all)
    if (app.restaurant(m.restaurantId) != null) m,
];

/// The one to open on: the latest that is on now, else the next to come.
int momentAt(List<Moment> day, double hour) {
  final on = day.lastIndexWhere((m) => m.at <= hour && m.isOn(hour));
  if (on >= 0) return on;
  final next = day.indexWhere((m) => m.at > hour);
  return next < 0 ? 0 : next;
}

/// The evening to plan: today's, or tomorrow's once today's is nearly over.
({String date, bool tomorrow}) get evening {
  final now = danang();
  final tomorrow = now.hour >= 20;
  final day = tomorrow ? now.add(const Duration(days: 1)) : now;
  return (date: day.toIso8601String().substring(0, 10), tomorrow: tomorrow);
}

/// Up to three times still free from 17:00, the full hours when there are enough of them.
List<String> eveningTimes(Json day) {
  final free = {
    for (final p in (day['periods'] as List).cast<Json>())
      if (p['closed'] != true)
        for (final s in (p['slots'] as List).cast<Json>())
          if (s['bookable'] == true) s['time'] as String,
  }.where((time) => time.compareTo('17:00') >= 0).toList()..sort();
  final full = free.where((time) => time.endsWith(':00')).toList();
  return (full.length >= 3 ? full : free).take(3).toList();
}

typedef Tables = ({Json restaurant, List<String> times});

/// The evening's free tables for two, restaurant by restaurant; one that does not answer is left out.
/// shortcut: one request per restaurant, so only the first 8 are asked; one route for all of them when there are more.
Future<List<Tables>> loadEvening(String date) async {
  final dinner = app.restaurants.where(
    (r) =>
        r['bookingEnabled'] == true &&
        (r['meals'] as List? ?? const []).contains('Dinner'),
  );
  Future<Tables> ask(Json r) async {
    try {
      final day = await loadDay(r['id'] as String, date, 2, app.lang);
      return (restaurant: r, times: eveningTimes(day));
    } catch (_) {
      return (restaurant: r, times: const <String>[]);
    }
  }

  final found = await Future.wait(dinner.take(8).map(ask));
  return found.where((f) => f.times.isNotEmpty).toList();
}
