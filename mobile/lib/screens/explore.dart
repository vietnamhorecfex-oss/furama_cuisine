import 'package:flutter/material.dart';

import '../l10n.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import '../util.dart';
import 'restaurant.dart';

/// Search (accent-insensitive, on the web's folded `search` field), by destination and by cuisine.
class ExploreTab extends StatefulWidget {
  const ExploreTab({super.key});

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = fold(_query.text.trim());
    final found = app.restaurants.where((r) {
      if (app.destFilter != null && r['dest'] != app.destFilter) return false;
      if (app.cuisineFilter != null &&
          !(r['cuisines'] as List).contains(app.cuisineFilter)) {
        return false;
      }
      return q.isEmpty ||
          (r['search'] as String? ?? fold(r['name'] as String)).contains(q);
    }).toList();
    final venues = app.destinations.where((d) => d['kind'] == 'venue').toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        PageHeader(
          t('restaurants'),
          note: t('restaurants_n', {'n': found.length}),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: t('search_hint'),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 20,
                      color: green,
                    ),
                  ),
                ),
              ),
              Rail(
                gap: 8,
                children: [
                  Choice(
                    t('all'),
                    selected: app.destFilter == null,
                    onTap: () => app.setFilters(cuisine: app.cuisineFilter),
                  ),
                  for (final d in venues)
                    Choice(
                      d['name'] as String? ?? '',
                      selected: app.destFilter == d['id'],
                      onTap: () => app.setFilters(
                        cuisine: app.cuisineFilter,
                        dest: d['id'] as String,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Rail(
                gap: 22,
                children: [
                  TextTab(
                    t('all_cuisines'),
                    selected: app.cuisineFilter == null,
                    onTap: () => app.setFilters(dest: app.destFilter),
                  ),
                  for (final c in app.cuisines)
                    TextTab(
                      c['label'] as String,
                      selected: app.cuisineFilter == c['id'],
                      onTap: () => app.setFilters(
                        dest: app.destFilter,
                        cuisine: c['id'] as String,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 56, 32, 32),
            child: Column(
              children: [
                const GoldRule(),
                const SizedBox(height: 16),
                Text(
                  t('no_results'),
                  textAlign: TextAlign.center,
                  style: serif(24),
                ),
                const SizedBox(height: 20),
                ActionButton(
                  t('clear'),
                  outlined: true,
                  onPressed: () {
                    _query.clear();
                    app.setFilters();
                  },
                ),
              ],
            ),
          )
        else
          // Keyed: a filter moves the rows that stay, and only the new ones come in.
          for (final (i, r) in found.indexed)
            Reveal(
              key: ValueKey(r['id']),
              index: i,
              from: const Offset(0, 10),
              child: RestaurantRow(r),
            ),
      ],
    );
  }
}
