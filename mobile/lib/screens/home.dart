import 'package:flutter/material.dart';

import '../api.dart';
import '../l10n.dart';
import '../main.dart' show LangMenu;
import '../state.dart';
import '../ui.dart';
import 'booking.dart';
import 'restaurant.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final bookable = app.restaurants
        .where((r) => r['bookingEnabled'] == true)
        .toList();
    const gap = SizedBox(height: 44);
    return Column(
      children: [
        const _Brand(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: app.reload,
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(t('hello')),
                      const SizedBox(height: 10),
                      Semantics(
                        header: true,
                        child: Text(t('home_q'), style: serif(34)),
                      ),
                      const SizedBox(height: 22),
                      const _SearchLink(),
                    ],
                  ),
                ),
                if (app.cuisines.isNotEmpty) ...[
                  gap,
                  SectionTitle(
                    t('cuisines'),
                    t('cuisines_h'),
                    onAll: () => app.goTab(1),
                  ),
                  Rail(
                    gap: 10,
                    children: [
                      for (final c in app.cuisines)
                        _Circle(
                          media: c['image'],
                          label: c['label'] as String,
                          onTap: () => app.goTab(1, cuisine: c['id'] as String),
                        ),
                    ],
                  ),
                ],
                gap,
                SectionTitle(
                  t('restaurants'),
                  t('restaurants_h'),
                  onAll: () => app.goTab(1),
                ),
                Rail(
                  children: [
                    for (final r in bookable) RestaurantCard(r, width: 220),
                  ],
                ),
                if (app.offers.isNotEmpty) ...[
                  gap,
                  ColoredBox(
                    color: sand,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionTitle(
                            t('offers'),
                            t('offers_h'),
                            onAll: () => app.goTab(2),
                          ),
                          Rail(
                            children: [
                              for (final o in app.offers)
                                SizedBox(width: 280, child: OfferCard(o)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (app.destinations.isNotEmpty) ...[
                  gap,
                  SectionTitle(t('destinations'), t('destinations_h')),
                  Rail(
                    children: [
                      for (final d in app.destinations) _DestinationCard(d),
                    ],
                  ),
                ],
                if (app.experiences.isNotEmpty) ...[
                  gap,
                  SectionTitle(t('experiences'), t('experiences_h')),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        const Divider(),
                        for (final e in app.experiences) _ExperienceRow(e),
                      ],
                    ),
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
        ),
      ],
    );
  }
}

/// The logo, the name, and the language.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: line)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
        child: Row(
          children: [
            Image.asset(
              'assets/mark.png',
              width: 36,
              height: 36,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Furama', style: serif(20)),
                  Text(
                    'DINING WORLD',
                    style: small(size: 8, spacing: .24, color: brown),
                  ),
                ],
              ),
            ),
            const LangMenu(),
          ],
        ),
      ),
    ),
  );
}

/// Looks like the search field and opens it in Explore.
class _SearchLink extends StatelessWidget {
  const _SearchLink();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(side: BorderSide(color: fieldLine)),
      child: InkWell(
        onTap: () => app.goTab(1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              const Icon(Icons.search, size: 20, color: green),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('search_hint'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: soft),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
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
      child: InkWell(
        onTap: open,
        child: SizedBox(
          width: 250,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pic(d['image'], width: 250, height: 190),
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
    );
  }
}

class _ExperienceRow extends StatelessWidget {
  const _ExperienceRow(this.e);
  final Json e;

  @override
  Widget build(BuildContext context) {
    final href = e['href'] as String?;
    return Semantics(
      link: href != null,
      child: InkWell(
        onTap: href == null ? null : () => openLink(siteUrl(href)),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e['title'] as String, style: serif(20)),
                    const SizedBox(height: 4),
                    Text(e['blurb'] as String, style: softText),
                  ],
                ),
              ),
              if (href != null) ...[
                const SizedBox(width: 12),
                const Icon(Icons.north_east, size: 18, color: green),
              ],
            ],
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
                Pic(
                  app.restaurant(o['restaurantId'] as String)?['image'],
                  width: double.infinity,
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
