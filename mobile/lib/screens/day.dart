import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../day.dart';
import '../l10n.dart';
import '../motion.dart';
import '../ui.dart';
import 'booking.dart';
import 'restaurant.dart';

/// The head of the home screen: the day at Furama, drawn by hand from morning to midnight. The photograph changes
/// in place, the sun crosses the sky and turns into the moon, and it opens on this hour.
class DayHead extends StatefulWidget {
  const DayHead(this.day, {super.key});
  final List<Moment> day;

  static double heightOf(BuildContext context) => math.max(
    MediaQuery.sizeOf(context).height * .76,
    300 + MediaQuery.textScalerOf(context).scale(230),
  );

  @override
  State<DayHead> createState() => _DayHeadState();
}

class _DayHeadState extends State<DayHead> {
  late final _pages = PageController(
    initialPage: momentAt(widget.day, hourOf(danang())),
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  double get _at =>
      (_pages.hasClients && _pages.position.haveDimensions
              ? _pages.page!
              : _pages.initialPage.toDouble())
          .clamp(0, widget.day.length - 1);

  @override
  Widget build(BuildContext context) {
    final now = hourOf(danang());
    final day = widget.day;
    return SizedBox(
      height: DayHead.heightOf(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(animation: _pages, builder: (_, _) => _Sky(day, _at)),
          PageView.builder(
            controller: _pages,
            itemCount: day.length,
            itemBuilder: (_, i) => _Words(day[i], now: now),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 84,
            left: 28,
            right: 28,
            height: 96,
            child: IgnorePointer(
              // The first time, the sun climbs from the morning to this hour.
              child: TweenAnimationBuilder(
                tween: Tween<double>(begin: still(context) ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 1600),
                curve: easeInOut,
                builder: (_, risen, _) => CustomPaint(
                  painter: _SunPainter(_pages, () => _at, day, risen),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The hour between two moments, as far as the finger has drawn.
double _hour(List<Moment> day, double at) {
  final a = day[at.floor()].at, b = day[at.ceil()].at;
  return a + (b - a) * (at - at.floor());
}

/// The photographs of the two moments the finger is between, one over the other, under the light of the hour.
class _Sky extends StatelessWidget {
  const _Sky(this.day, this.at);
  final List<Moment> day;
  final double at;

  static const _light = [
    (6.0, Color(0xFFE7A98B)),
    (11.0, Color(0xFF7FB3B5)),
    (16.0, Color(0xFFE0A24E)),
    (18.5, Color(0xFF8E4A2A)),
    (22.0, Color(0xFF14243A)),
  ];

  static Color _lightAt(double hour) {
    for (var i = 1; i < _light.length; i++) {
      final (from, a) = _light[i - 1];
      final (to, b) = _light[i];
      if (hour <= to) {
        return Color.lerp(a, b, ((hour - from) / (to - from)).clamp(0, 1))!;
      }
    }
    return _light.last.$2;
  }

  Widget _photo(BuildContext context, int i, double opacity) => Opacity(
    key: ValueKey(i),
    opacity: opacity,
    child: Transform.scale(
      scale: still(context) ? 1 : 1 + (at - i).abs() * .08,
      child: Pic({
        'url': '/assets/${day[i].photo}.jpg',
        'alt': '',
      }, ground: night),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final i = at.floor(), next = at.ceil();
    final light = _lightAt(_hour(day, at));
    Widget shade(List<double> stops, List<Color> colors) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: stops,
          colors: colors,
        ),
      ),
    );
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _photo(context, i, 1),
          if (next != i) _photo(context, next, at - i),
          shade(
            const [0, .42],
            [
              Color.lerp(light, night, .45)!.withValues(alpha: .86),
              light.withValues(alpha: 0),
            ],
          ),
          shade(
            const [.38, .66, 1],
            [
              for (final a in [.0, .78, .96]) night.withValues(alpha: a),
            ],
          ),
        ],
      ),
    );
  }
}

/// The sun's way over the day, a gold line behind it, a dot for each moment.
class _SunPainter extends CustomPainter {
  _SunPainter(Listenable pages, this.at, this.day, this.risen)
    : super(repaint: pages);
  final double Function() at;
  final List<Moment> day;
  final double risen;

  static const _dawn = 5.5, _midnight = 24.0;

  static Offset _place(double hour, Size size) {
    final x = (hour - _dawn) / (_midnight - _dawn);
    return Offset(size.width * x, size.height * (1 - math.sin(x * math.pi)));
  }

  static Path _way(double to, Size size) {
    final path = Path()..moveTo(0, size.height);
    for (var hour = _dawn; hour < to; hour += .25) {
      final p = _place(hour, size);
      path.lineTo(p.dx, p.dy);
    }
    final end = _place(to, size);
    return path..lineTo(end.dx, end.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final hour = _dawn + (_hour(day, at()) - _dawn) * risen;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = onGreen.withValues(alpha: .35);
    canvas.drawPath(_way(_midnight, size), line);
    canvas.drawPath(
      _way(hour, size),
      line
        ..color = gold
        ..strokeWidth = 1.5,
    );
    for (final m in day) {
      canvas.drawCircle(
        _place(m.at, size),
        2,
        Paint()..color = m.at <= hour ? gold : onGreen.withValues(alpha: .7),
      );
    }

    // From sunset on, something covers the disc until a crescent is left.
    final centre = _place(hour, size);
    final dusk = ((hour - 17) / 3).clamp(0.0, 1.0);
    final light = Color.lerp(const Color(0xFFFFD98A), onGreen, dusk)!;
    final glow = Rect.fromCircle(center: centre, radius: 26);
    canvas.drawCircle(
      centre,
      26,
      Paint()
        ..shader = RadialGradient(
          colors: [light.withValues(alpha: .55), light.withValues(alpha: 0)],
        ).createShader(glow),
    );
    Path disc(Offset at, double radius) =>
        Path()..addOval(Rect.fromCircle(center: at, radius: radius));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        disc(centre, 11),
        disc(centre + Offset(24 - 18 * dusk, -14 + 10 * dusk), 10),
      ),
      Paint()..color = light,
    );
  }

  @override
  bool shouldRepaint(_SunPainter old) => true;
}

class _Words extends StatelessWidget {
  const _Words(this.m, {required this.now});
  final Moment m;
  final double now;

  @override
  Widget build(BuildContext context) {
    final r = m.restaurant;
    final on = now >= m.at && m.isOn(now);
    final books = r['bookingEnabled'] == true;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openRestaurant(context, r, ''),
      child: Padding(
        // Below the sun's way.
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 188,
          20,
          26,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: LayoutBuilder(
                // A long line in large text gets smaller before it is cut.
                builder: (_, box) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: SizedBox(
                    width: box.maxWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          color: on ? gold : night.withValues(alpha: .6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            m.when(now),
                            style: TextStyle(
                              color: on ? greenButton : onGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          header: true,
                          child: Text(
                            m.title,
                            style: serif(34, color: onGreen),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${r['name']}\n${m.detail}',
                          style: softText.copyWith(color: sand, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ActionButton(
              t(books ? 'book' : 'see'),
              onDark: true,
              onPressed: () => books
                  ? openBooking(
                      context,
                      restaurantId: m.restaurantId,
                      offerId: m.offerId,
                    )
                  : openRestaurant(context, r, ''),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tables for two still free this evening: a tap on a time is a booking already half made.
class EveningTables extends StatefulWidget {
  const EveningTables({super.key});

  @override
  State<EveningTables> createState() => _EveningTablesState();
}

class _EveningTablesState extends State<EveningTables> {
  final _when = evening;
  late final _found = loadEvening(_when.date);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _found,
    builder: (context, answer) {
      final found = answer.data;
      if (found != null && found.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              t('tables_for_two'),
              t(_when.tomorrow ? 'tables_tomorrow' : 'tables_tonight'),
            ),
            if (found == null)
              const SizedBox(height: 120, child: Center(child: Thinking()))
            else
              for (final (i, f) in found.indexed)
                Reveal(
                  index: i,
                  child: _TableRow(f.restaurant, f.times, _when.date),
                ),
          ],
        ),
      );
    },
  );
}

class _TableRow extends StatelessWidget {
  const _TableRow(this.r, this.times, this.date);
  final Json r;
  final List<String> times;
  final String date;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
    child: Panel(
      onTap: () => openRestaurant(context, r, ''),
      child: Row(
        children: [
          Pic(r['image'], width: 92, height: 108),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r['name'] as String,
                    style: serif(19),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final time in times)
                        Choice(
                          time,
                          onTap: () => openBooking(
                            context,
                            restaurantId: r['id'] as String,
                            date: date,
                            time: time,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
