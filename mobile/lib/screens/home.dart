import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../day.dart';
import '../l10n.dart';
import '../main.dart' show LangMenu;
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import 'booking.dart';
import 'day.dart';
import 'restaurant.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _scroll = ScrollController();

  /// A phone keeps the app for days: coming back later asks for this hour's day and tables.
  late final _life = AppLifecycleListener(
    onResume: () {
      if (danang().difference(_seen).inMinutes >= 15) app.reload();
    },
  );
  Json? _content;
  DateTime _seen = danang();

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookable = app.restaurants
        .where((r) => r['bookingEnabled'] == true)
        .toList();
    final day = moments;
    if (_content != app.content) {
      _content = app.content;
      _seen = danang();
    }
    const gap = SizedBox(height: 44);
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: app.reload,
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.only(
              top: day.isEmpty ? 60 + MediaQuery.paddingOf(context).top : 0,
              bottom: 88,
            ),
            children: [
              if (day.isNotEmpty) DayHead(day, key: ObjectKey(app.content)),
              gap,
              // New content is another look at the tables.
              EveningTables(key: ObjectKey(app.content)),
              if (app.cuisines.isNotEmpty) ...[
                SectionTitle(
                  t('cuisines'),
                  t('cuisines_h'),
                  onAll: () => app.goTab(1),
                ),
                Rail(
                  gap: 10,
                  reveal: true,
                  children: [
                    for (final c in app.cuisines)
                      _Circle(
                        media: c['image'],
                        label: c['label'] as String,
                        onTap: () => app.goTab(1, cuisine: c['id'] as String),
                      ),
                  ],
                ),
                gap,
              ],
              SectionTitle(
                t('restaurants'),
                t('restaurants_h'),
                onAll: () => app.goTab(1),
              ),
              Rail(
                reveal: true,
                children: [
                  for (final r in bookable)
                    RestaurantCard(r, width: 220, from: 'home'),
                ],
              ),
              if (app.destinations.isNotEmpty) ...[
                gap,
                SectionTitle(t('destinations'), t('destinations_h')),
                Rail(
                  reveal: true,
                  children: [
                    for (final d in app.destinations) _DestinationCard(d),
                  ],
                ),
              ],
              if (app.stories.isNotEmpty) ...[
                gap,
                SectionTitle(
                  t('stories'),
                  t('stories_h'),
                  onAll: () => app.goTab(2, stories: true),
                ),
                TwoColumns([for (final s in app.stories) StoryCard(s)]),
              ],
              const SizedBox(height: 32),
              const Center(child: PrivacyLink()),
            ],
          ),
        ),
        _Brand(
          scroll: _scroll,
          // Over the photograph until its words have gone by.
          until: day.isEmpty ? -1 : DayHead.heightOf(context) * .4,
        ),
      ],
    );
  }
}

/// The logo and the language: light over the photograph, then a white bar.
class _Brand extends StatelessWidget {
  const _Brand({required this.scroll, required this.until});
  final ScrollController scroll;
  final double until;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: scroll,
    builder: (context, _) {
      final bar = (scroll.hasClients ? scroll.offset : 0) > until;
      return AnnotatedRegion(
        value: (bar ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
            .copyWith(statusBarColor: Colors.transparent),
        child: AnimatedContainer(
          duration: brisk,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: bar ? 1 : 0),
            border: Border(
              bottom: BorderSide(color: line.withValues(alpha: bar ? 1 : 0)),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
              child: Row(
                children: [
                  BrandLogo(onDark: !bar),
                  const Spacer(),
                  LangMenu(onDark: !bar),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Circle extends StatelessWidget {
  const _Circle({
    required this.media,
    required this.label,
    required this.onTap,
  });
  final Object? media;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Press(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: gold),
                ),
                child: ClipOval(child: Pic(media, width: 64, height: 64)),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard(this.d);
  final Json d;

  @override
  Widget build(BuildContext context) {
    final venue = d['kind'] == 'venue';
    final open = venue ? () => app.goTab(1, dest: d['id'] as String) : null;
    return Semantics(
      button: venue,
      child: Press(
        child: InkWell(
          onTap: open,
          child: SizedBox(
            width: 250,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DriftPic(d['image'], height: 190),
                const SizedBox(height: 12),
                Text((d['cardTitle'] as List).join(' '), style: serif(20)),
                const SizedBox(height: 4),
                Text(
                  venue ? (d['cardBlurb'] as List).join(' ') : t('coming'),
                  style: softText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An offer of today over its restaurant's picture; it opens the booking there.
class OfferCard extends StatelessWidget {
  const OfferCard(this.o, {super.key, this.picture = true});
  final Json o;
  final bool picture;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Panel(
      onTap: () => openBooking(
        context,
        restaurantId: o['restaurantId'] as String,
        offerId: o['id'] as int,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (picture)
                DriftPic(
                  app.restaurant(o['restaurantId'] as String)?['image'],
                  height: 180,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (picture) ...[
                      Eyebrow(o['venue'] as String),
                      const SizedBox(height: 8),
                    ],
                    Text(o['title'] as String, style: serif(22)),
                    const SizedBox(height: 6),
                    Text(o['detail'] as String, style: softText),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Flexible(child: Text(caps(t('view_offer')), style: small())),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, size: 16, color: green),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A story: picture, "Category · date", title; it opens on the web.
class StoryCard extends StatelessWidget {
  const StoryCard(this.s, {super.key});
  final Json s;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: Press(
      child: InkWell(
        onTap: () => openLink(siteUrl(s['href'] as String)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 4 / 3, child: Pic(s['image'])),
            const SizedBox(height: 10),
            Text(
              s['kicker'] as String,
              style: const TextStyle(color: brown, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(s['title'] as String, style: serif(18)),
          ],
        ),
      ),
    ),
  );
}

/// The web's privacy page, in the language the content came in (the web has no pages in the others).
class PrivacyLink extends StatelessWidget {
  const PrivacyLink({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: () =>
          openLink(siteUrl('/${app.content?['locale'] ?? 'en'}/privacy')),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          t('privacy'),
          style: softText.copyWith(decoration: TextDecoration.underline),
        ),
      ),
    ),
  );
}
