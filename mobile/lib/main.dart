import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/booking.dart';
import 'screens/chat.dart';
import 'screens/explore.dart';
import 'screens/home.dart';
import 'screens/member.dart';
import 'screens/mine.dart';
import 'screens/news.dart';
import 'l10n.dart';
import 'member.dart';
import 'motion.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  runApp(const FuramaApp());
}

/// The locale also tells the phone which Han shapes to draw, Japanese or Chinese.
Locale _locale(String code) => code == 'zh-hans'
    ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans')
    : Locale(code);

class FuramaApp extends StatelessWidget {
  const FuramaApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => MaterialApp(
      title: 'Furama Dining World',
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: _locale(app.lang),
      supportedLocales: [for (final (code, _, _) in languages) _locale(code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => AnnotatedRegion(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: child!,
      ),
      home: app.welcomed ? const Shell() : const WelcomeScreen(),
    ),
  );
}

/// The first thing the app ever shows: a Furama restaurant lit for dinner, the logo, the language, the way in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // On a very tall or a sideways screen the picture still meets the words.
    final photo = screen.height * .72;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => Scaffold(
          backgroundColor: night,
          body: Stack(
            children: [
              // The photograph settles back as the logo opens over it.
              SizedBox(
                height: photo,
                width: double.infinity,
                child: ClipRect(
                  child: TweenAnimationBuilder(
                    tween: Tween<double>(
                      begin: still(context) ? 1 : 1.12,
                      end: 1,
                    ),
                    duration: const Duration(milliseconds: 2400),
                    curve: easeOut,
                    builder: (_, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: Image.asset(
                      'assets/welcome.webp',
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              // Dark behind the logo and behind the words, clear over the lit house between them.
              SizedBox(
                height: photo + 1,
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .37, .56, .82, 1],
                      colors: [
                        for (final a in [.9, .78, .08, .78, 1.0])
                          night.withValues(alpha: a),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Unveil(
                              child: BrandLogo(onDark: true, stacked: true),
                            ),
                            const SizedBox(height: 120),
                            const _Welcome(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      // Another language is another set of words: they change places.
      Reveal(
        index: 4,
        child: Swap(
          child: Column(
            key: ValueKey(app.lang),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  t('tagline'),
                  textAlign: TextAlign.center,
                  style: serif(34, color: onGreen),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                t('welcome_sub'),
                textAlign: TextAlign.center,
                style: softText.copyWith(fontSize: 15, color: sand),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      const Reveal(index: 5, child: _LanguageGrid()),
      const SizedBox(height: 18),
      Reveal(
        index: 6,
        child: ActionButton(
          t('start'),
          onDark: true,
          onPressed: () async {
            await app.welcome();
            if (context.mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const Shell()),
              );
            }
          },
        ),
      ),
    ],
  );
}

/// All the languages, three to a row, each in its own words; a gold line under the chosen one.
class _LanguageGrid extends StatelessWidget {
  const _LanguageGrid();

  Widget _cell((String, String, String) l) {
    final (code, _, name) = l;
    final selected = app.lang == code;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => app.setLang(code),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedDefaultTextStyle(
                  duration: quick,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: theme.textTheme.bodyMedium!.fontFamily,
                    fontFamilyFallback: const ['sans-serif'],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: selected ? onGreen : chipLine,
                  ),
                  child: Text(name, locale: _locale(code)),
                ),
                const SizedBox(height: 5),
                DrawnLine(
                  on: selected,
                  width: 28,
                  height: 2,
                  alignment: Alignment.center,
                  duration: brisk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          for (final row in [languages.take(3), languages.skip(3)])
            Row(children: [for (final l in row) _cell(l)]),
        ],
      ),
    ),
  );
}

/// The current language, opening the list of all of them.
class LangMenu extends StatelessWidget {
  const LangMenu({super.key, this.onDark = false});
  final bool onDark;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: t('language'),
    onSelected: app.setLang,
    position: PopupMenuPosition.under,
    itemBuilder: (_) => [
      for (final (code, _, name) in languages)
        PopupMenuItem(
          value: code,
          child: Row(
            children: [
              Expanded(child: Text(name, locale: _locale(code))),
              if (code == app.lang)
                const Icon(Icons.check, size: 18, color: green),
            ],
          ),
        ),
    ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 56),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            languages.firstWhere((l) => l.$1 == app.lang).$2,
            style: small(
              size: 12,
              spacing: .1,
              color: onDark ? onGreen : green,
            ),
          ),
          Icon(Icons.expand_more, size: 18, color: onDark ? onGreen : green),
        ],
      ),
    ),
  );
}

/// While the first content loads: the mark inside a turning gold ring.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      const SizedBox.square(
        dimension: 84,
        child: CircularProgressIndicator(strokeWidth: 1.5, color: gold),
      ),
      Image.asset(
        'assets/mark.webp',
        width: 44,
        height: 44,
        excludeFromSemantics: true,
      ),
    ],
  );
}

/// The four tabs, and the bar with "Reserve" in the middle.
class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.content == null) {
          return Scaffold(
            body: Center(
              child: app.loadError == null
                  ? const _Waiting()
                  : Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(t('load_error'), textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          ActionButton(t('retry'), onPressed: app.reload),
                          // No network at the restaurant's door: the kept card still opens.
                          if (member.signedIn) ...[
                            const SizedBox(height: 10),
                            ActionButton(
                              t('my_code'),
                              outlined: true,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const CodeScreen(),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          );
        }
        return Scaffold(
          // Not const: each change of the app state redraws the tabs.
          body: IndexedStack(
            index: app.tab,
            children: [
              for (final (i, tab) in [
                HomeTab(),
                ExploreTab(),
                NewsTab(),
                MineTab(),
              ].indexed)
                TabPane(active: app.tab == i, child: tab),
            ],
          ),
          floatingActionButton: ChatButton(),
          bottomNavigationBar: _TabBar(),
        );
      },
    );
  }
}

/// As the web's phone tab bar: white cells edge to edge, the primary one solid green.
class _TabBar extends StatelessWidget {
  const _TabBar();

  @override
  Widget build(BuildContext context) {
    Widget cell(
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool selected = false,
      bool primary = false,
    }) {
      final color = primary ? onGreen : (selected ? green : soft);
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: primary ? green : Colors.white,
            child: InkWell(
              onTap: onTap,
              child: Container(
                height: 68,
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 22, color: color),
                    const SizedBox(height: 4),
                    // A long label shrinks to its cell; the five stay one size at any text setting.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          caps(label),
                          textScaler: TextScaler.noScaling,
                          style: small(size: 10, spacing: .06, color: color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget tab(int i, IconData icon, String label) =>
        cell(icon, label, () => app.goTab(i), selected: app.tab == i);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Stack(
          children: [
            Row(
              children: [
                tab(0, Icons.wb_twilight, t('tab_home')),
                tab(1, Icons.search, t('restaurants')),
                cell(
                  Icons.calendar_today_outlined,
                  t('book'),
                  () => openBooking(context),
                  primary: true,
                ),
                tab(2, Icons.newspaper_outlined, t('offers')),
                app.members == null
                    ? tab(3, Icons.bookmark_border, t('tab_mine'))
                    : tab(3, Icons.qr_code_2, t('tab_card')),
              ],
            ),
            // The gold line slides to the chosen tab, over "Reserve", which is no tab.
            IgnorePointer(
              child: AnimatedSlide(
                offset: Offset(app.tab < 2 ? app.tab + .0 : app.tab + 1, 0),
                duration: still(context) ? Duration.zero : brisk,
                curve: easeInOut,
                child: FractionallySizedBox(
                  widthFactor: 1 / 5,
                  child: Container(height: 2, color: gold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
