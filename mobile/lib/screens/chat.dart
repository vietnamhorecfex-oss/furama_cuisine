import 'package:flutter/material.dart';

import '../api.dart';
import '../chat.dart';
import '../l10n.dart';
import '../motion.dart';
import '../ui.dart';
import 'booking.dart';
import 'restaurant.dart';

/// The round button over every tab; the chat grows out of it.
class ChatButton extends StatelessWidget {
  const ChatButton({super.key});

  @override
  Widget build(BuildContext context) => Press(
    child: Ringed(
      child: SizedBox.square(
        dimension: 56,
        child: Material(
          color: green,
          shape: const CircleBorder(),
          elevation: 3,
          child: IconButton(
            tooltip: t('chat_title'),
            onPressed: () {
              final box = context.findRenderObject()! as RenderBox;
              Navigator.push(
                context,
                GrowRoute<void>(
                  from: box.localToGlobal(box.size.center(Offset.zero)),
                  builder: (_) => const ChatScreen(),
                ),
              );
            },
            icon: const Icon(Icons.chat_bubble_outline, color: onGreen),
          ),
        ),
      ),
    ),
  );
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  /// What was said before the screen opened is just there; only what is new arrives.
  final _old = chat.messages.length;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty || chat.thinking) return;
    _text.clear();
    chat.ask(text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: chat,
      builder: (context, _) {
        final said = [greeting, ...chat.messages];
        return Column(
          children: [
            PageHeader(t('chat_title'), back: true),
            Expanded(
              // From the top while it is short; once it is long, the last words stay in view.
              child: Align(
                alignment: Alignment.topCenter,
                child: ListView(
                  reverse: true,
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  children: [
                    if (chat.thinking)
                      _Said(
                        key: ValueKey('thinking ${said.length}'),
                        child: Semantics(
                          liveRegion: true,
                          label: t('chat_thinking'),
                          child: const Align(
                            alignment: Alignment.centerLeft,
                            child: Thinking(),
                          ),
                        ),
                      )
                    else if (said.last.asks.isNotEmpty)
                      _Asks(
                        said.last.asks,
                        key: ValueKey('asks ${said.length}'),
                      ),
                    for (final (i, m) in said.indexed.toList().reversed)
                      m.mine
                          ? _Mine(m, key: ValueKey(i), fresh: i > _old)
                          : _Answer(
                              m,
                              key: ValueKey(i),
                              fresh: i > _old || _old == 0,
                            ),
                    Padding(
                      key: const ValueKey('note'),
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text(t('chat_note'), style: softText),
                    ),
                  ],
                ),
              ),
            ),
            BottomBar(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 10,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: t('chat_hint'),
                        counterText: '',
                      ),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (_, value, _) {
                      final ready =
                          value.text.trim().isNotEmpty && !chat.thinking;
                      return Press(
                        child: AnimatedContainer(
                          duration: quick,
                          width: 56,
                          height: 56,
                          color: ready ? greenButton : chipLine,
                          child: Material(
                            type: MaterialType.transparency,
                            child: IconButton(
                              tooltip: t('chat_send'),
                              onPressed: ready ? _send : null,
                              icon: Icon(
                                Icons.arrow_upward,
                                color: ready ? onGreen : soft,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The assistant's side: the flower of the mark, and what it says beside it.
class _Said extends StatelessWidget {
  const _Said({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20, right: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Image.asset('assets/mark.webp', width: 26, excludeFromSemantics: true),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    ),
  );
}

class _Mine extends StatelessWidget {
  const _Mine(this.m, {super.key, required this.fresh});
  final Message m;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final words = Padding(
      padding: const EdgeInsets.only(left: 56, bottom: 20),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          color: green,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            m.text,
            style: const TextStyle(color: onGreen, fontSize: 15, height: 1.45),
          ),
        ),
      ),
    );
    // Up from the box it was typed in.
    return fresh ? Reveal(from: const Offset(0, 28), child: words) : words;
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.m, {super.key, required this.fresh});
  final Message m;
  final bool fresh;

  static const _style = TextStyle(color: ink, fontSize: 15, height: 1.55);

  @override
  Widget build(BuildContext context) {
    Widget place(int i, Widget child) => fresh
        ? Reveal(index: i + 2, from: const Offset(-24, 0), child: child)
        : child;
    final said = _Said(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fresh
              ? Semantics(
                  liveRegion: true,
                  child: Spoken(m.text, style: _style),
                )
              : Text(m.text, style: _style),
          for (final (i, r) in m.restaurants.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 14 : 8),
              child: place(i, _Card(r)),
            ),
          if (m.phone case final phone?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: place(
                m.restaurants.length,
                Align(
                  alignment: Alignment.centerLeft,
                  child: Choice(
                    '${t('call')} ${phone['display']}',
                    onTap: () => openLink('tel:${phone['tel']}'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    // Reveal keeps it alive: scrolled away and back, it is not said again.
    return fresh ? Reveal(from: Offset.zero, child: said) : said;
  }
}

/// A restaurant in an answer: its page, and its table when it takes bookings here.
class _Card extends StatelessWidget {
  const _Card(this.r);
  final Json r;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => openRestaurant(context, r, ''),
    child: Row(
      children: [
        Pic(r['image'], width: 84, height: 92),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r['name'] as String, style: serif(18)),
                Text(
                  r['type'] as String? ?? '',
                  style: softText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        if (r['bookingEnabled'] == true)
          TextButton(
            onPressed: () =>
                openBooking(context, restaurantId: r['id'] as String),
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 48),
              foregroundColor: green,
              textStyle: small(),
              shape: const RoundedRectangleBorder(),
            ),
            child: Text(caps(t('book'))),
          )
        else
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Icon(Icons.chevron_right, size: 20, color: green),
          ),
      ],
    ),
  );
}

/// The questions to tap, under the last answer.
class _Asks extends StatelessWidget {
  const _Asks(this.asks, {super.key});
  final List<Ask> asks;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 38),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, ask) in asks.indexed)
          Reveal(
            index: i + 2,
            child: Choice(ask.label, onTap: () => chat.pick(ask)),
          ),
      ],
    ),
  );
}
