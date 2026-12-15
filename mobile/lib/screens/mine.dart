import 'package:flutter/material.dart';

import '../api.dart';
import '../l10n.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import '../util.dart';
import 'booking.dart';
import 'member.dart';

String _when(Json b) =>
    '${shortDate(b['date'] as String, app.lang)} · ${b['time']} · ${t('guests_n', {'n': b['guests']})}';

/// The member card, when the web has the programme on; then the bookings sent from this phone: upcoming first,
/// then past ones to book again.
class MineTab extends StatelessWidget {
  const MineTab({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today =
        '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
    final upcoming =
        app.bookings
            .where((b) => (b['date'] as String).compareTo(today) >= 0)
            .toList()
          ..sort(
            (a, b) => '${a['date']} ${a['time']}'.compareTo(
              '${b['date']} ${b['time']}',
            ),
          );
    final past = app.bookings
        .where((b) => (b['date'] as String).compareTo(today) < 0)
        .toList();

    final card = app.members != null;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Semantics(header: true, child: Eyebrow(text)),
    );

    return Column(
      children: [
        card
            ? PageHeader(t('card_title'))
            : PageHeader(t('mine_title'), note: t('mine_note')),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 88),
            children: [
              if (card) const CardSection(),
              if (app.bookings.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: card ? 40 : 80),
                  child: Column(
                    children: [
                      const GoldRule(),
                      const SizedBox(height: 16),
                      Text(
                        t('empty_mine'),
                        textAlign: TextAlign.center,
                        style: serif(24),
                      ),
                      const SizedBox(height: 24),
                      ActionButton(
                        t('book'),
                        onPressed: () => openBooking(context),
                      ),
                    ],
                  ),
                )
              else ...[
                if (card)
                  Padding(
                    padding: const EdgeInsets.only(top: 36),
                    child: Semantics(
                      header: true,
                      child: Text(t('mine_title'), style: serif(26)),
                    ),
                  ),
                if (upcoming.isNotEmpty) ...[
                  heading(t('upcoming')),
                  for (final (i, b) in upcoming.indexed)
                    Reveal(
                      key: ValueKey(b['reference']),
                      index: i,
                      child: _Upcoming(b),
                    ),
                ],
                if (past.isNotEmpty) ...[
                  heading(t('past')),
                  const Divider(),
                  for (final (i, b) in past.indexed)
                    Reveal(
                      key: ValueKey(b['reference']),
                      index: i,
                      child: _Past(b),
                    ),
                ],
                const SizedBox(height: 18),
                Text(t('change_call'), style: softText),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming(this.b);
  final Json b;

  @override
  Widget build(BuildContext context) {
    final r = app.restaurant(b['restaurantId'] as String?);
    final phone = r?['phone'] as Json?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Pic(r?['image'], width: 72, height: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: gold),
                          ),
                          child: Eyebrow(
                            t(
                              b['status'] == 'confirmed'
                                  ? 'status_confirmed'
                                  : 'status_requested',
                            ),
                            size: 10,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(b['restaurantName'] as String, style: serif(21)),
                        const SizedBox(height: 2),
                        Text(_when(b), style: softText),
                        const SizedBox(height: 4),
                        SelectableText(
                          b['reference'] as String,
                          style: small(size: 12, spacing: .1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            ActionCells([
              if (phone != null)
                (
                  Icons.call_outlined,
                  t('call'),
                  () => openLink('tel:${phone['tel']}'),
                ),
              (
                Icons.refresh,
                t('rebook'),
                () => openBooking(
                  context,
                  restaurantId: b['restaurantId'] as String,
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Past extends StatelessWidget {
  const _Past(this.b);
  final Json b;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: line)),
    ),
    child: Row(
      children: [
        Pic(
          app.restaurant(b['restaurantId'] as String?)?['image'],
          width: 52,
          height: 52,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b['restaurantName'] as String, style: serif(18)),
              const SizedBox(height: 2),
              Text(_when(b), style: softText),
              Text(
                b['reference'] as String,
                style: small(size: 11, spacing: .1, color: soft),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () =>
              openBooking(context, restaurantId: b['restaurantId'] as String),
          child: Text(caps(t('rebook')), style: small()),
        ),
      ],
    ),
  );
}
