import 'package:flutter/material.dart';

import '../l10n.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import 'home.dart' show OfferCard, StoryCard;

/// Offers of today, or the stories (which open on the web).
class NewsTab extends StatelessWidget {
  const NewsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final stories = app.newsStories || app.offers.isEmpty;
    return Column(
      children: [
        PageHeader(
          t('news_title'),
          child: Rail(
            gap: 24,
            children: [
              if (app.offers.isNotEmpty)
                TextTab(
                  t('offers'),
                  selected: !stories,
                  onTap: () => app.goTab(2),
                ),
              TextTab(
                t('stories'),
                selected: stories,
                onTap: () => app.goTab(2, stories: true),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            // Each tab keeps its own place.
            key: ValueKey(stories),
            padding: const EdgeInsets.only(top: 20, bottom: 88),
            children: stories
                ? [
                    TwoColumns([for (final s in app.stories) StoryCard(s)]),
                  ]
                : [
                    for (final (i, o) in app.offers.indexed)
                      Reveal(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: OfferCard(o),
                        ),
                      ),
                  ],
          ),
        ),
      ],
    );
  }
}
