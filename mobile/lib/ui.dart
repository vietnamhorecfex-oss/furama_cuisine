import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'l10n.dart';
import 'state.dart';

/* "Light, as the web" (mockup V3): the web's own tokens (styles/tokens.css), cream ground, white cards, square corners. */

const cream = Color(0xFFF7F2E8);
const sand = Color(0xFFECE4D3);
const green = Color(0xFF1F3D34);
const greenButton = Color(0xFF17342B);
const onGreen = Color(0xFFFAF7F0);
const gold = Color(0xFFC6A664); // rules and marks only: too pale for text
const brown = Color(0xFF7A6B47);
const ink = Color(0xFF232323);
const soft = Color(0xFF5E5B53);
const line = Color(0xFFE4DCCB);
const chipLine = Color(0xFFD8CDB5);
const fieldLine = Color(0xFF8C8270);
const disabled = Color(0xFFA9A396);
const errorText = Color(0xFFB3261E);

const _sans = 'BeVietnamPro';

/// The app's two faces hold Latin and Vietnamese. Thai, Korean, Japanese and Chinese come from the phone's own
/// Noto fonts; they take no capitals and no letter spacing, and need taller lines.
bool get latin => app.lang == 'vi' || app.lang == 'en';

String caps(String s) => latin ? s.toUpperCase() : s;

TextStyle serif(double size, {Color color = green}) => TextStyle(
  fontFamily: 'CrimsonPro',
  fontFamilyFallback: const ['serif'],
  fontSize: size,
  fontWeight: FontWeight.w400,
  height: latin ? 1.2 : 1.4,
  color: color,
);

/// Small capitals, widely spaced: eyebrows, buttons, tab labels.
TextStyle small({
  double size = 11,
  double spacing = .16,
  Color color = green,
}) => TextStyle(
  fontFamily: _sans,
  fontFamilyFallback: const ['sans-serif'],
  fontSize: latin ? size : size + 1.5,
  fontWeight: FontWeight.w600,
  letterSpacing: latin ? size * spacing : 0,
  color: color,
);

const softText = TextStyle(color: soft, fontSize: 13, height: 1.5);

OutlineInputBorder _field(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: color, width: width),
    );

final theme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: green,
    primary: green,
    surface: cream,
    onSurface: ink,
    error: errorText,
  ),
  fontFamily: _sans,
  fontFamilyFallback: const ['sans-serif'],
  scaffoldBackgroundColor: cream,
  dividerTheme: const DividerThemeData(color: line, space: 1, thickness: 1),
  popupMenuTheme: const PopupMenuThemeData(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(side: BorderSide(color: line)),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    hintStyle: const TextStyle(color: soft),
    errorMaxLines: 3,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: _field(fieldLine),
    enabledBorder: _field(fieldLine),
    focusedBorder: _field(green, 2),
    errorBorder: _field(errorText, 2),
    focusedErrorBorder: _field(errorText, 2),
  ),
);

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = brown, this.size = 11});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    caps(text),
    style: small(size: size, color: color),
  );
}

/// The short gold rule.
class GoldRule extends StatelessWidget {
  const GoldRule({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(width: 32, height: 1, color: gold);
}

/// The white bar a screen opens with: its title, an optional way back and a note, and what hangs under them.
class PageHeader extends StatelessWidget {
  const PageHeader(
    this.title, {
    super.key,
    this.note,
    this.back = false,
    this.child,
  });
  final String title;
  final String? note;
  final bool back;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: line)),
    ),
    child: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(back ? 4 : 20, 8, 20, 8),
            child: Row(
              children: [
                if (back)
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: t('back'),
                    icon: const Icon(Icons.chevron_left, color: green),
                  ),
                Expanded(
                  // The note drops under the title when they do not fit side by side.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: serif(back ? 26 : 32)),
                      ),
                      if (note != null) Eyebrow(note!),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ?child,
        ],
      ),
    ),
  );
}

/// A white card with a hairline edge.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const RoundedRectangleBorder(side: BorderSide(color: line)),
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A choice in a box: green when chosen, struck through when full, faded when it cannot be picked.
class Choice extends StatelessWidget {
  const Choice(
    this.label, {
    super.key,
    this.selected = false,
    this.strike = false,
    this.onTap,
  });
  final String label;
  final bool selected;
  final bool strike;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Material(
        color: selected ? green : (enabled ? Colors.white : Colors.transparent),
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? green : (enabled ? chipLine : line),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? onGreen : (enabled ? ink : disabled),
                    fontWeight: FontWeight.w500,
                    decoration: strike ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A choice in a row of words, marked by a gold underline.
class TextTab extends StatelessWidget {
  const TextTab(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 32),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? gold : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? green : soft,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The full-width call to action: solid green, or outlined when it is the second one. Null onPressed dims it.
class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.outlined = false,
  });
  final String label;
  final bool outlined;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: outlined ? Colors.transparent : greenButton,
      foregroundColor: outlined ? green : onGreen,
      disabledBackgroundColor: const Color(0xFFE9E2D2),
      disabledForegroundColor: soft,
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      shape: RoundedRectangleBorder(
        side: outlined ? const BorderSide(color: green) : BorderSide.none,
      ),
      textStyle: small(size: 12),
    ),
    child: Text(caps(label), textAlign: TextAlign.center),
  );
}

/// The white bar at the foot of a screen that holds its action.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: child,
      ),
    ),
  );
}

/// Call, Map, Menu: equal cells split by hairlines.
class ActionCells extends StatelessWidget {
  const ActionCells(this.cells, {super.key});
  final List<(IconData, String, VoidCallback)> cells;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (icon, label, onTap)) in cells.indexed) ...[
          if (i > 0) const VerticalDivider(width: 1),
          Expanded(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 14,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 20, color: green),
                      const SizedBox(height: 6),
                      Text(
                        caps(label),
                        textAlign: TextAlign.center,
                        style: small(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A picture from the content (a Media), cover-fit; a plain sand frame while it loads, when there is none or it fails.
class Pic extends StatelessWidget {
  const Pic(this.media, {super.key, this.width, this.height});
  final Object? media;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final url = mediaUrl(media);
    final alt = ((media as Json?)?['alt'] as String?) ?? '';
    return Container(
      width: width,
      height: height,
      color: chipLine,
      child: url == null
          ? null
          : Image.network(
              url,
              width: width,
              height: height,
              fit: BoxFit.cover,
              semanticLabel: alt.isEmpty ? null : alt,
              excludeFromSemantics: alt.isEmpty,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
    );
  }
}

/// A section's eyebrow and serif title, with "View all" when there is more.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.eyebrow, this.title, {super.key, this.onAll});
  final String eyebrow;
  final String title;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(eyebrow),
              const SizedBox(height: 6),
              Semantics(header: true, child: Text(title, style: serif(26))),
            ],
          ),
        ),
        if (onAll != null)
          Semantics(
            button: true,
            child: InkWell(
              onTap: onAll,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.only(left: 12, bottom: 6),
                child: Align(
                  alignment: Alignment.bottomRight,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(caps(t('see_all')), style: small()),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A horizontal rail with the side padding of the page, as tall as its tallest card (text size and script vary).
class Rail extends StatelessWidget {
  const Rail({super.key, required this.children, this.gap = 14});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: children,
      ),
    ),
  );
}

/// Cards two to a row, each row as tall as it needs.
class TwoColumns extends StatelessWidget {
  const TwoColumns(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      spacing: 24,
      children: [
        for (var i = 0; i < children.length; i += 2)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Expanded(child: children[i]),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Opens a tel:, https: or map link outside the app.
Future<void> openLink(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
