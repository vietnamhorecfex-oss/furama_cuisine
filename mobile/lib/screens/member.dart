import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../api.dart';
import '../l10n.dart';
import '../member.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import '../util.dart';
import 'home.dart';
import 'sign_in.dart';

/// The ground of each tier's card, from the first to the last: sea, wine, night, then the darkest.
const _grounds = [
  Color(0xFF28505A),
  Color(0xFF5E2F33),
  Color(0xFF35305A),
  Color(0xFF15181A),
];
Color _ground(int tier) => _grounds[tier.clamp(0, _grounds.length - 1)];

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

/// What opens the "Card" tab: the card and its gifts, or the way to get one.
class CardSection extends StatefulWidget {
  const CardSection({super.key});

  @override
  State<CardSection> createState() => _CardSectionState();
}

class _CardSectionState extends State<CardSection> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Back from the pocket: the desk may have scanned the card meanwhile.
    _life = AppLifecycleListener(onResume: member.refresh);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: member,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Swap(
        child: member.signedIn
            ? Column(
                key: const ValueKey('card'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(child: _Card(member.card!, member.tierIndex)),
                  for (final (i, gift) in member.gifts.indexed)
                    Reveal(
                      key: ValueKey(gift['id']),
                      index: i + 1,
                      child: _Gift(gift),
                    ),
                  const SizedBox(height: 14),
                  Reveal(
                    index: 2,
                    child: Panel(
                      onTap: () => _open(context, const MemberScreen()),
                      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t('card_more'),
                              style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: green),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : const _Join(key: ValueKey('join')),
      ),
    ),
  );
}

/// The coloured ground both cards share, with Furama's mark set large into its corner.
class _CardGround extends StatelessWidget {
  const _CardGround({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 700),
    curve: easeInOut,
    color: color,
    child: Stack(
      children: [
        Positioned(
          right: -34,
          top: -26,
          child: Opacity(
            opacity: .14,
            child: Image.asset(
              'assets/mark.webp',
              width: 190,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(20), child: child),
      ],
    ),
  );
}

/// No card yet: what it is, the tiers as they are today, and the button.
class _Join extends StatelessWidget {
  const _Join({super.key});

  @override
  Widget build(BuildContext context) {
    final tiers = ((app.members?['tiers'] as List?) ?? const []).cast<Json>();
    return Reveal(
      child: _CardGround(
        color: _ground(0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(t('join_h'), style: serif(30, color: onGreen)),
            ),
            const SizedBox(height: 10),
            Text(t('join_d'), style: softText.copyWith(color: sand)),
            const SizedBox(height: 18),
            for (final (i, tier) in tiers.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 5, right: 12),
                      decoration: BoxDecoration(
                        color: _ground(i),
                        border: Border.all(color: gold),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        tier['name'] as String,
                        style: const TextStyle(
                          color: onGreen,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _from(tier),
                        textAlign: TextAlign.end,
                        style: softText.copyWith(color: sand),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            ActionButton(
              t('join_btn'),
              onDark: true,
              onPressed: () => _open(context, const SignInScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

/// "From 8 visits"; the first tier comes with the card.
String _from(Json tier) => tier['minVisits'] == 0
    ? t('tier_first')
    : t('tier_min', {'n': tier['minVisits']});

/// The member's own card.
class _Card extends StatelessWidget {
  const _Card(this.card, this.index);

  /// Given, not read from `member`: signing out empties that while this card still fades away.
  final Json card;
  final int index;

  @override
  Widget build(BuildContext context) {
    final tier = card['tier'] as Json;
    final next = card['next'] as Json?;
    final visits = card['visits'] as int;
    final from = tier['minVisits'] as int;
    return _CardGround(
      color: _ground(index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(t('tier'), color: gold),
          const SizedBox(height: 4),
          Text(tier['name'] as String, style: serif(40, color: onGreen)),
          const SizedBox(height: 2),
          Text(
            card['name'] as String,
            style: const TextStyle(
              color: onGreen,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            t('points_n', {
              'n': ((card['points'] as Json?)?['balance'] as int?) ?? 0,
            }),
            style: serif(24, color: gold),
          ),
          const SizedBox(height: 14),
          Text(
            t('visits_n', {'n': visits}),
            style: const TextStyle(color: onGreen, fontSize: 13),
          ),
          const SizedBox(height: 8),
          _Progress(
            next == null
                ? 1
                : (visits - from) / ((next['minVisits'] as int) - from),
          ),
          const SizedBox(height: 8),
          Text(
            next == null
                ? t('tier_top')
                : t('to_next', {
                    'n': (next['minVisits'] as int) - visits,
                    'tier': next['name'],
                  }),
            style: softText.copyWith(color: sand),
          ),
          const SizedBox(height: 20),
          ActionButton(
            t('my_code'),
            onDark: true,
            onPressed: () => _open(context, const CodeScreen()),
          ),
        ],
      ),
    );
  }
}

/// How far the next tier is: the gold part grows to its length, and from there on with each visit.
class _Progress extends StatelessWidget {
  const _Progress(this.done);
  final double done;

  @override
  Widget build(BuildContext context) => Container(
    height: 4,
    width: double.infinity,
    color: onGreen.withValues(alpha: .22),
    child: TweenAnimationBuilder(
      tween: Tween<double>(
        begin: still(context) ? null : 0,
        end: done.clamp(0, 1),
      ),
      duration: still(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: easeInOut,
      builder: (_, value, child) => Transform.scale(
        scaleX: value,
        alignment: Alignment.centerLeft,
        child: child,
      ),
      child: const ColoredBox(color: gold),
    ),
  );
}

class _Gift extends StatelessWidget {
  const _Gift(this.gift);
  final Json gift;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Panel(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.card_giftcard, color: brown),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(t('gift'), size: 10),
                const SizedBox(height: 4),
                Text(giftOf(gift) ?? '', style: serif(20)),
                const SizedBox(height: 2),
                Text(
                  t('gift_until', {
                    'date': shortDate(gift['expiresOn'] as String, app.lang),
                  }),
                  style: softText,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The QR for the desk. While it is open the app asks how the card stands, and answers the scan by itself.
class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key});

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  /// Two minutes of asking; after that the tab asks again when it is opened.
  int _left = 24;
  late final Timer _timer;

  // The card as it stood before the scan.
  late final int _visit;
  late final int _tier;
  late final Set<Object?> _gifts;

  int get _latest => member.history.isEmpty
      ? 0
      : int.parse(member.history.first['id'] as String);

  @override
  void initState() {
    super.initState();
    _visit = _latest;
    _tier = member.tierIndex;
    _gifts = {for (final g in member.gifts) g['id']};
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_left-- <= 0) return timer.cancel();
      member.refresh();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: member,
      builder: (context, _) {
        final scanned = member.signedIn && _latest > _visit;
        if (scanned) _timer.cancel();
        return Column(
          children: [
            PageHeader(t('my_code'), back: true),
            if (member.signedIn)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                  child: Swap(
                    child: scanned
                        ? _Scanned(
                            key: const ValueKey('scanned'),
                            tierUp: member.tierIndex > _tier,
                            gifts: member.gifts
                                .where((g) => !_gifts.contains(g['id']))
                                .toList(),
                          )
                        : const _Code(key: ValueKey('code')),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Code extends StatelessWidget {
  const _Code({super.key});

  @override
  Widget build(BuildContext context) {
    final code = member.card!['code'] as String;
    // The desk's own page for this card (app/admin/(shell)/check-in/[code]): any phone's camera opens it.
    final qr = QrImage(
      QrCode(payload: QrPayload.fromString('$apiBase/admin/check-in/$code')),
    );
    return Column(
      children: [
        Semantics(
          label: t('my_code'),
          image: true,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(24),
            constraints: const BoxConstraints(maxWidth: 320),
            child: AspectRatio(
              aspectRatio: 1,
              // Grows out of its middle, once; whole within half a second, so a desk never waits for it.
              child: TweenAnimationBuilder(
                tween: Tween<double>(begin: still(context) ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 480),
                curve: easeOut,
                builder: (_, value, _) =>
                    CustomPaint(painter: QrPainter(qr, value)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SelectableText(
          // In fours, to be read out when a camera will not.
          RegExp('.{4}').allMatches(code).map((m) => m[0]).join(' '),
          style: small(size: 16, spacing: .12),
        ),
        const SizedBox(height: 18),
        Text(
          t('code_hint'),
          textAlign: TextAlign.center,
          style: softText.copyWith(fontSize: 14),
        ),
      ],
    );
  }
}

/// A QR code, black on the white around it; [shown] is how far from the middle it has come.
class QrPainter extends CustomPainter {
  QrPainter(this.image, this.shown);
  final QrImage image;
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    final n = image.moduleCount;
    final side = size.width / n;
    final middle = (n - 1) / 2;
    final reach = shown * middle * math.sqrt2 + .001;
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        final far = Offset(col - middle, row - middle).distance;
        if (far > reach || !image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(col * side, row * side, side, side),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter old) => old.shown != shown || old.image != image;
}

/// The desk has scanned the card: the visit, and, when it brought one, the new tier and its gift.
class _Scanned extends StatelessWidget {
  const _Scanned({super.key, required this.tierUp, required this.gifts});
  final bool tierUp;
  final List<Json> gifts;

  @override
  Widget build(BuildContext context) {
    final words = tierUp
        ? t('tier_up', {'tier': (member.card!['tier'] as Json)['name']})
        : t('visits_n', {'n': member.card!['visits']});
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          const SizedBox(height: 12),
          const DrawnMark(confirmed: true),
          const SizedBox(height: 24),
          Reveal(
            index: 3,
            child: Column(
              children: [
                Eyebrow(t('checked_in')),
                const SizedBox(height: 10),
                Text(
                  words,
                  textAlign: TextAlign.center,
                  style: serif(tierUp ? 38 : 28),
                ),
                if (tierUp) ...[
                  const SizedBox(height: 16),
                  const DrawnLine(
                    width: 120,
                    height: 2,
                    alignment: Alignment.center,
                    duration: Duration(milliseconds: 1200),
                  ),
                ],
              ],
            ),
          ),
          for (final (i, gift) in gifts.indexed)
            Reveal(index: i + 5, child: _Gift(gift)),
          const SizedBox(height: 28),
          Reveal(
            index: 6,
            child: ActionButton(
              t('see_card'),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// All the tiers, the visits, and the member's own details with the ways out.
class MemberScreen extends StatelessWidget {
  const MemberScreen({super.key});

  Future<void> _erase(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(),
        content: Text(t('erase_q')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(caps(t('back')), style: small()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(caps(t('erase')), style: small(color: errorText)),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await member.erase();
      navigator.popUntil((r) => r.isFirst);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t('err_try'))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: member,
      builder: (context, _) => Column(
        children: [
          PageHeader(t('card_title'), back: true),
          if (member.signedIn) Expanded(child: _details(context)),
        ],
      ),
    ),
  );

  Widget _details(BuildContext context) {
    final card = member.card!;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Semantics(header: true, child: Eyebrow(text)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        heading(t('tiers')),
        for (final (i, tier) in member.tiers.indexed)
          Reveal(
            index: i,
            child: _TierRow(
              tier,
              color: _ground(i),
              now: i == member.tierIndex,
            ),
          ),
        heading(t('points')),
        _Line(t('points'), t('points_n', {'n': member.points['balance']})),
        if ((member.points['expiring'] as int? ?? 0) > 0 &&
            member.points['expiringOn'] != null)
          _Line(
            '',
            t('points_expiring', {
              'n': member.points['expiring'],
              'date': shortDate(
                member.points['expiringOn'] as String,
                app.lang,
              ),
            }),
          ),
        if (member.bills.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(t('points_empty'), style: softText),
          )
        else
          for (final b in member.bills)
            _Line(
              b['restaurantName'] as String,
              '+${b['points']} · ${shortDate(b['day'] as String, app.lang)}',
            ),
        heading(t('history')),
        if (member.history.isEmpty)
          Text(t('history_empty'), style: softText)
        else
          for (final v in member.history)
            _Line(
              v['restaurantName'] as String,
              shortDate(v['day'] as String, app.lang),
            ),
        heading(t('account')),
        _Line(t('name'), card['name'] as String),
        if (card['email'] != null) _Line('Email', card['email'] as String),
        _Line(t('phone'), (card['phone'] as String?) ?? '–'),
        const SizedBox(height: 20),
        ActionButton(
          t('edit'),
          outlined: true,
          onPressed: () => _open(context, const EditScreen()),
        ),
        const SizedBox(height: 10),
        ActionButton(
          t('sign_out'),
          outlined: true,
          onPressed: () {
            Navigator.pop(context);
            member.signOut();
          },
        ),
        const SizedBox(height: 10),
        const Center(child: PrivacyLink()),
        Center(
          child: TextButton(
            onPressed: () => _erase(context),
            child: Text(t('erase'), style: const TextStyle(color: errorText)),
          ),
        ),
      ],
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow(this.tier, {required this.color, required this.now});
  final Json tier;
  final Color color;

  /// The member's own: its colour fills the row.
  final bool now;

  @override
  Widget build(BuildContext context) {
    final gift = giftOf(tier);
    final quiet = softText.copyWith(color: now ? sand : soft);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: now,
        child: Container(
          padding: const EdgeInsets.only(left: 6),
          color: color,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: now ? color : Colors.white,
              border: now ? null : Border.all(color: line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        tier['name'] as String,
                        style: serif(21, color: now ? onGreen : green),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _from(tier),
                        textAlign: TextAlign.end,
                        style: quiet,
                      ),
                    ),
                  ],
                ),
                if (gift != null) ...[
                  const SizedBox(height: 4),
                  Text(gift, style: quiet),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A name and its value on a hairline.
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Text(label),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: softText),
          ),
        ],
      ),
    ),
  );
}
