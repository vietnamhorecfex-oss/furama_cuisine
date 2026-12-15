import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ui.dart';

/*
 * The app's movement, in one place. It only moves and fades (nothing is laid
 * out again), runs once and settles, and is short where a guest taps often.
 * With the phone's "remove animations" on, what comes in still fades but
 * nothing travels, grows or draws itself.
 */

/// Coming in and answering a touch.
const easeOut = Cubic(.23, 1, .32, 1);

/// Going from one place to another on the screen.
const easeInOut = Cubic(.77, 0, .175, 1);

const quick = Duration(milliseconds: 160);
const brisk = Duration(milliseconds: 240);

bool still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Fades in and travels [from] to its place the first time it is on the screen. [index] staggers neighbours.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.from = const Offset(0, 18),
  });
  final Widget child;
  final int index;
  final Offset from;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static const _run = 420, _step = 55;
  late final int _wait = math.min(widget.index, 6) * _step;
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _run + _wait),
  );
  late final _in = CurvedAnimation(
    parent: _controller,
    curve: Interval(_wait / (_run + _wait), 1, curve: easeOut),
  );
  ScrollPosition? _scroll;
  bool _started = false;

  /// A list drops what scrolls away; kept, it does not come in a second time.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _scroll?.removeListener(_lookSoon);
    _scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position
      ?..addListener(_lookSoon);
    _lookSoon();
  }

  /// After the frame: a scroll tells its listeners before the list has moved its children.
  void _lookSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _look());

  void _look() {
    if (_started || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    if (box.localToGlobal(Offset.zero).dy > MediaQuery.sizeOf(context).height) {
      return;
    }
    _started = true;
    _scroll?.removeListener(_lookSoon);
    _controller.forward();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_lookSoon);
    _in.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final from = still(context) ? Offset.zero : widget.from;
    return FadeTransition(
      opacity: _in,
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: _in,
        builder: (_, child) =>
            Transform.translate(offset: from * (1 - _in.value), child: child),
        child: widget.child,
      ),
    );
  }
}

/// The logo, the first time the app opens: uncovered from the top down by a soft edge of light.
class Unveil extends StatelessWidget {
  const Unveil({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1500),
    curve: easeInOut,
    builder: (_, value, child) => still(context)
        ? Opacity(opacity: value, child: child)
        : ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Colors.white, Color(0x00FFFFFF)],
              // The edge starts above the logo and leaves below it.
              stops: [value * 1.3 - .3, value * 1.3],
            ).createShader(rect),
            child: child,
          ),
    child: child,
  );
}

/// Gives a little under the finger; lets go when the finger starts to scroll.
class Press extends StatefulWidget {
  const Press({super.key, required this.child});
  final Widget child;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  Offset? _at;

  void _set(Offset? at) {
    if ((at == null) != (_at == null)) setState(() => _at = at);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _set(e.position),
    onPointerMove: (e) {
      if (_at != null && (e.position - _at!).distance > 10) _set(null);
    },
    onPointerUp: (_) => _set(null),
    onPointerCancel: (_) => _set(null),
    child: AnimatedScale(
      scale: _at != null && !still(context) ? .97 : 1,
      duration: quick,
      curve: easeOut,
      child: widget.child,
    ),
  );
}

/// One thing in the place of another: the old one fades as the new one comes in from [from] (a share of its size).
class Swap extends StatelessWidget {
  const Swap({
    super.key,
    required this.child,
    this.from = const Offset(0, .06),
  });

  /// Keyed by what it shows: a new key is a new thing.
  final Widget child;
  final Offset from;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: brisk,
    reverseDuration: quick,
    switchInCurve: easeOut,
    switchOutCurve: easeOut.flipped,
    // The old one takes no room: what is below moves once, not twice.
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final p in previous)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: ExcludeSemantics(child: p)),
          ),
        ?current,
      ],
    ),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: still(context)
          ? child
          : SlideTransition(
              position: Tween(
                begin: child.key == this.child.key ? from : -from,
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
    ),
    child: child,
  );
}

/// A gold line that opens from [alignment] when [on], and closes the same way. Off the screen it draws itself once.
class DrawnLine extends StatelessWidget {
  const DrawnLine({
    super.key,
    this.on = true,
    this.width,
    this.height = 1,
    this.alignment = Alignment.centerLeft,
    this.duration = const Duration(milliseconds: 700),
  });
  final bool on;
  final double? width;
  final double height;
  final Alignment alignment;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: still(context) ? null : 0, end: on ? 1 : 0),
    duration: still(context) ? Duration.zero : duration,
    curve: easeInOut,
    builder: (_, value, child) =>
        Transform.scale(scaleX: value, alignment: alignment, child: child),
    child: Container(width: width, height: height, color: gold),
  );
}

/// A tab that has just been chosen comes in with a short fade; it keeps its state and its place.
class TabPane extends StatefulWidget {
  const TabPane({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<TabPane> createState() => _TabPaneState();
}

class _TabPaneState extends State<TabPane> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: brisk,
    value: 1,
  );
  late final _in = CurvedAnimation(parent: _controller, curve: easeOut);

  @override
  void didUpdateWidget(TabPane old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _in.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _in, child: widget.child);
}

/// A picture that drifts inside its frame as its rail is drawn past: near things move, far things follow.
class DriftPic extends StatelessWidget {
  const DriftPic(this.media, {super.key, required this.height});
  final Object? media;
  final double height;

  @override
  Widget build(BuildContext context) {
    final rail = Scrollable.maybeOf(context, axis: Axis.horizontal);
    final picture = Pic(media, height: height, width: double.infinity);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: rail == null || still(context)
          ? picture
          : Flow(delegate: _Drift(rail, context), children: [picture]),
    );
  }
}

class _Drift extends FlowDelegate {
  _Drift(this.rail, this.frame) : super(repaint: rail.position);
  final ScrollableState rail;
  final BuildContext frame;

  static const _spare = .16; // how much wider than its frame the picture is

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: constraints.maxWidth * (1 + _spare),
        height: constraints.maxHeight,
      );

  @override
  void paintChildren(FlowPaintingContext context) {
    final view = rail.context.findRenderObject()! as RenderBox;
    final box = frame.findRenderObject()! as RenderBox;
    final centre = box
        .localToGlobal(box.size.center(Offset.zero), ancestor: view)
        .dx;
    // 0 at the left edge of the rail's window, 1 at its right edge.
    final at = (centre / view.size.width).clamp(0.0, 1.0);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        -context.size.width * _spare * at,
        0,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_Drift old) => old.rail != rail || old.frame != frame;
}

/// How every screen comes in: a fade with a short slide from the side it will leave by.
class PageMotion extends PageTransitionsBuilder {
  const PageMotion();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final slide = animation.drive(CurveTween(curve: easeOut));
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: const Interval(0, .6))),
      child: still(context)
          ? child
          : SlideTransition(
              position: slide.drive(
                Tween(begin: const Offset(.08, 0), end: Offset.zero),
              ),
              child: child,
            ),
    );
  }
}

/// The mark of a sent booking: a gold ring draws itself, then a tick (confirmed) or a clock's hands (waiting),
/// and one gold ripple leaves it.
class DrawnMark extends StatefulWidget {
  const DrawnMark({super.key, required this.confirmed});
  final bool confirmed;

  @override
  State<DrawnMark> createState() => _DrawnMarkState();
}

class _DrawnMarkState extends State<DrawnMark>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    still(context) ? _controller.value = 1 : _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(72),
    painter: _MarkPainter(_controller, widget.confirmed),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.progress, this.confirmed) : super(repaint: progress);
  final Animation<double> progress;
  final bool confirmed;

  double _part(double begin, double end, Curve curve) =>
      Interval(begin, end, curve: curve).transform(progress.value);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final ripple = _part(.5, 1, easeOut);
    if (ripple > 0 && ripple < 1) {
      canvas.drawCircle(
        centre,
        radius * (1 + ripple * .7),
        line
          ..color = gold.withValues(alpha: (1 - ripple) * .7)
          ..strokeWidth = 1.5,
      );
    }

    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      -math.pi / 2,
      2 * math.pi * _part(0, .5, easeInOut),
      false,
      line
        ..color = gold
        ..strokeWidth = 1.5,
    );

    Offset at(double x, double y) => centre + Offset(x, y) * radius;
    final sign = Path();
    if (confirmed) {
      sign
        ..moveTo(at(-.32, .02).dx, at(-.32, .02).dy)
        ..lineTo(at(-.08, .26).dx, at(-.08, .26).dy)
        ..lineTo(at(.36, -.24).dx, at(.36, -.24).dy);
    } else {
      sign
        ..moveTo(at(0, -.5).dx, at(0, -.5).dy)
        ..lineTo(centre.dx, centre.dy)
        ..lineTo(at(.32, .2).dx, at(.32, .2).dy);
    }
    final metric = sign.computeMetrics().first;
    final drawn = _part(.4, .75, easeOut);
    if (drawn == 0) return;
    canvas.drawPath(
      metric.extractPath(0, metric.length * drawn),
      line
        ..color = green
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.confirmed != confirmed;
}

/// Words that arrive one after the other, as someone says them. They are all laid out from the start: nothing jumps.
class Spoken extends StatelessWidget {
  const Spoken(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (still(context)) return Text(text, style: style);
    // Scripts without spaces are said by the letter.
    var parts = RegExp(r'\s*\S+').allMatches(text).map((m) => m[0]!).toList();
    if (text.length > parts.length * 12) parts = text.characters.toList();
    const tail = 5; // how many words are still fading at one moment
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: math.min(260 + parts.length * 28, 1300)),
      builder: (_, value, _) => Text.rich(
        TextSpan(
          children: [
            for (final (i, part) in parts.indexed)
              TextSpan(
                text: part,
                style: TextStyle(
                  color: style.color!.withValues(
                    alpha: ((value * (parts.length + tail) - i) / tail).clamp(
                      0,
                      1,
                    ),
                  ),
                ),
              ),
          ],
        ),
        style: style,
        semanticsLabel: text,
      ),
    );
  }
}

/// Three gold dots in a wave, while an answer is on its way. Still phones get three still dots.
class Thinking extends StatefulWidget {
  const Thinking({super.key});

  @override
  State<Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<Thinking>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still(context) ? _controller.stop() : _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(34, 24), painter: _DotsPainter(_controller));
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.progress) : super(repaint: progress);
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      // Each dot rises and falls in the first half of its turn, a little after the one before.
      final at = (progress.value - i * .14) % 1;
      final up = at < .5 ? math.sin(at * 2 * math.pi) : 0.0;
      canvas.drawCircle(
        Offset(4 + i * 13, size.height / 2 + 2 - up * 6),
        3.5,
        Paint()..color = gold.withValues(alpha: .55 + up * .45),
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}

/// A screen that grows out of the round button that opened it, and goes back into it.
class GrowRoute<T> extends PageRouteBuilder<T> {
  GrowRoute({required Offset from, required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 480),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, animation, _, child) {
          final fade = FadeTransition(
            opacity: animation.drive(
              CurveTween(curve: const Interval(.3, .85)),
            ),
            child: child,
          );
          if (still(context)) return fade;
          // The button's own green spreads first; the screen comes up in it.
          return ClipPath(
            clipper: _Grow(animation, from),
            child: ColoredBox(color: green, child: fade),
          );
        },
      );
}

class _Grow extends CustomClipper<Path> {
  _Grow(this.progress, this.from) : super(reclip: progress);
  final Animation<double> progress;
  final Offset from;

  @override
  Path getClip(Size size) {
    final far = [
      for (final corner in [
        Offset.zero,
        Offset(size.width, 0),
        Offset(0, size.height),
        Offset(size.width, size.height),
      ])
        (corner - from).distance,
    ].reduce(math.max);
    final grown = easeInOut.transform(progress.value);
    return Path()
      ..addOval(Rect.fromCircle(center: from, radius: 28 + (far - 28) * grown));
  }

  @override
  bool shouldReclip(_Grow old) => old.from != from;
}

/// A gold ring that draws itself once around [child].
class Ringed extends StatelessWidget {
  const Ringed({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: still(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 1400),
    curve: easeInOut,
    builder: (_, value, child) =>
        CustomPaint(foregroundPainter: _RingPainter(value), child: child),
    child: child,
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.drawn);
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    (Offset.zero & size).deflate(4),
    -math.pi / 2,
    2 * math.pi * drawn,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = gold,
  );

  @override
  bool shouldRepaint(_RingPainter old) => old.drawn != drawn;
}
