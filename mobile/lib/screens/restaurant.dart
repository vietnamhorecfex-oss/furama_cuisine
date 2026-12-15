import 'package:flutter/material.dart';

import '../api.dart';
import '../l10n.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import 'booking.dart';
import 'home.dart' show OfferCard;

void openRestaurant(BuildContext context, Json r, String photo) =>
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RestaurantScreen(r, photo: photo)),
    );

/// The card's photograph, which flies to the head of the page it opens and back. [tag] is one per card on the screen.
class _FlyingPic extends StatelessWidget {
  const _FlyingPic({required this.tag, required this.child});
  final String tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !still(context),
    child: Hero(tag: tag, child: child),
  );
}

String? _destName(Json r) =>
    app.destination(r['dest'] as String?)?['name'] as String?;

/// A rail card: picture, name, type and destination.
class RestaurantCard extends StatelessWidget {
  const RestaurantCard(
    this.r, {
    super.key,
    required this.width,
    required this.from,
  });
  final Json r;
  final double width;

  /// The place the card stands in: the same restaurant can be on the screen behind another tab.
  final String from;

  @override
  Widget build(BuildContext context) {
    final dest = _destName(r);
    final photo = '$from>${r['id']}';
    return Semantics(
      button: true,
      child: Press(
        child: InkWell(
          onTap: () => openRestaurant(context, r, photo),
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FlyingPic(
                  tag: photo,
                  child: Pic(r['image'], width: width, height: width * .75),
                ),
                const SizedBox(height: 12),
                Text(r['name'] as String, style: serif(20)),
                const SizedBox(height: 4),
                Text(r['type'] as String? ?? '', style: softText),
                if (dest != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    dest,
                    style: const TextStyle(color: brown, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A list row for Explore: picture, destination, name, type, and how it books.
class RestaurantRow extends StatelessWidget {
  const RestaurantRow(this.r, {super.key});
  final Json r;

  @override
  Widget build(BuildContext context) {
    final dest = _destName(r);
    final photo = 'explore>${r['id']}';
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => openRestaurant(context, r, photo),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              _FlyingPic(
                tag: photo,
                child: Pic(r['image'], width: 88, height: 88),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dest != null) ...[
                      Eyebrow(dest, size: 10),
                      const SizedBox(height: 4),
                    ],
                    Text(r['name'] as String, style: serif(20)),
                    const SizedBox(height: 2),
                    Text(r['type'] as String? ?? '', style: softText),
                    if (r['bookingEnabled'] != true && r['phone'] != null)
                      Text(
                        t('phone_only'),
                        style: const TextStyle(color: brown, fontSize: 12),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 20, color: green),
            ],
          ),
        ),
      ),
    );
  }
}

/// One restaurant: its page from the CMS when it has one, else what the catalogue knows.
class RestaurantScreen extends StatefulWidget {
  const RestaurantScreen(this.r, {super.key, this.photo = ''});
  final Json r;

  /// The tag of the photograph that flies here from the card.
  final String photo;

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends State<RestaurantScreen> {
  Json? _detail;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.r['hasDetailPage'] == true) {
      // A failed load leaves the catalogue's picture and name: the page still books and calls.
      loadRestaurant(widget.r['slug'] as String, app.lang).then((d) {
        if (mounted) setState(() => _detail = d);
      }, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final d = _detail;
    final phone = (d?['phone'] ?? r['phone']) as Json?;
    final map =
        (d?['map'] ?? app.destination(r['dest'] as String?)?['map']) as String?;
    final menu = d?['menu'] as Json?;
    final highlights = ((d?['highlights'] as List?) ?? const []).cast<Json>();
    final offers = app.offers
        .where((o) => o['restaurantId'] == r['id'])
        .toList();
    final more = app.restaurants
        .where((x) => x['dest'] == r['dest'] && x['id'] != r['id'])
        .toList();
    final destName = _destName(r);
    final kicker = (d?['kicker'] as String?) ?? destName;
    final bookable = r['bookingEnabled'] == true;
    const side = EdgeInsets.symmetric(horizontal: 20);

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              _Head(
                scroll: _scroll,
                child: _FlyingPic(
                  tag: widget.photo,
                  // The page's own portrait takes over from the card's picture once it has come.
                  child: Stack(
                    children: [
                      Pic(r['image'], height: 440, width: double.infinity),
                      if (d?['portrait'] != null)
                        Pic(
                          d!['portrait'],
                          height: 440,
                          width: double.infinity,
                          ground: Colors.transparent,
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (kicker != null) ...[
                      Reveal(index: 2, child: Eyebrow(kicker)),
                      const SizedBox(height: 10),
                    ],
                    Reveal(
                      index: 3,
                      child: Semantics(
                        header: true,
                        child: Text(r['name'] as String, style: serif(42)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Reveal(
                      index: 4,
                      child: Text(r['type'] as String? ?? '', style: softText),
                    ),
                    const SizedBox(height: 16),
                    const GoldRule(),
                  ],
                ),
              ),
              if (phone != null || map != null || menu?['kind'] == 'pdf')
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border.symmetric(
                      horizontal: BorderSide(color: line),
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ActionCells([
                      if (phone != null)
                        (
                          Icons.call_outlined,
                          t('call'),
                          () => openLink('tel:${phone['tel']}'),
                        ),
                      if (map != null)
                        (Icons.place_outlined, t('map'), () => openLink(map)),
                      if (menu?['kind'] == 'pdf')
                        (
                          Icons.description_outlined,
                          t('menu'),
                          () => openLink(mediaUrl(menu)!),
                        ),
                    ]),
                  ),
                ),
              if (d?['story'] != null) ...[
                const SizedBox(height: 36),
                Reveal(
                  child: Padding(
                    padding: side,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Eyebrow((d!['storyLabel'] as String?) ?? t('story')),
                        const SizedBox(height: 12),
                        Text(
                          d['story'] as String,
                          style: serif(20, color: ink).copyWith(height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (highlights.isNotEmpty) ...[
                const SizedBox(height: 40),
                SectionTitle(
                  t('highlights'),
                  (d!['highlightsTitle'] as String?) ??
                      t('at', {'name': r['name']}),
                ),
                TwoColumns([
                  for (final h in highlights)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(aspectRatio: 4 / 3, child: Pic(h['image'])),
                        const SizedBox(height: 10),
                        Text(h['title'] as String, style: serif(18)),
                        const SizedBox(height: 4),
                        Text(h['detail'] as String, style: softText),
                      ],
                    ),
                ]),
              ],
              if (offers.isNotEmpty) ...[
                const SizedBox(height: 40),
                ColoredBox(
                  color: sand,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        Eyebrow(t('offers')),
                        for (final o in offers)
                          Reveal(child: OfferCard(o, picture: false)),
                      ],
                    ),
                  ),
                ),
              ],
              if (more.isNotEmpty && destName != null) ...[
                const SizedBox(height: 40),
                SectionTitle(t('more_at'), destName),
                Rail(
                  reveal: true,
                  children: [
                    for (final x in more)
                      RestaurantCard(x, width: 160, from: widget.photo),
                  ],
                ),
              ],
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: t('back'),
                icon: const Icon(Icons.chevron_left, color: green),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: line),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: !bookable && phone == null
          ? null
          : BottomBar(
              child: bookable
                  ? ActionButton(
                      t('book'),
                      onPressed: () =>
                          openBooking(context, restaurantId: r['id'] as String),
                    )
                  : ActionButton(
                      '${t('call')} ${phone!['display']}',
                      onPressed: () => openLink('tel:${phone['tel']}'),
                    ),
            ),
    );
  }
}

/// The photograph at the head of the page: it follows the scroll at a slower pace, so the words pass over it, and
/// grows a little when the page is pulled down.
class _Head extends StatelessWidget {
  const _Head({required this.scroll, required this.child});
  final ScrollController scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (still(context)) return child;
    return ClipRect(
      child: AnimatedBuilder(
        animation: scroll,
        builder: (_, child) {
          final y = scroll.hasClients ? scroll.offset : 0.0;
          return Transform.translate(
            offset: Offset(0, y > 0 ? y * .4 : 0),
            child: Transform.scale(
              scale: y < 0 ? 1 - y / 440 : 1,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          );
        },
        child: child,
      ),
    );
  }
}
