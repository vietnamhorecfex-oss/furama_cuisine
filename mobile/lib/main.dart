import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/booking.dart';
import 'screens/explore.dart';
import 'screens/home.dart';
import 'screens/mine.dart';
import 'screens/news.dart';
import 'l10n.dart';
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
      title: 'Furama Dining',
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

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset(
                'assets/welcome.jpg',
                height: MediaQuery.sizeOf(context).height * .39,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Image.asset(
                            'assets/mark.png',
                            width: 40,
                            height: 40,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Eyebrow('Furama Dining World', color: green),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const GoldRule(),
                      const SizedBox(height: 14),
                      Semantics(
                        header: true,
                        child: Text(t('tagline'), style: serif(34)),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t('welcome_sub'),
                        style: softText.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 22),
                      const _LanguageGrid(),
                      const SizedBox(height: 32),
                      ActionButton(
                        t('start'),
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
                    ],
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

/// All the languages, three to a row, each in its own words.
class _LanguageGrid extends StatelessWidget {
  const _LanguageGrid();

  Widget _cell((String, String, String) l) {
    final (code, _, name) = l;
    return Expanded(
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final selected = app.lang == code;
          return Semantics(
            button: true,
            selected: selected,
            child: Material(
              color: selected ? green : cream,
              child: InkWell(
                onTap: () => app.setLang(code),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.all(6),
                  child: Center(
                    heightFactor: 1,
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      locale: _locale(code),
                      style: TextStyle(
                        color: selected ? onGreen : ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: fieldLine),
      color: chipLine,
    ),
    child: Column(
      spacing: 1,
      children: [
        for (final row in [languages.take(3), languages.skip(3)])
          Row(spacing: 1, children: [for (final l in row) _cell(l)]),
      ],
    ),
  );
}

/// The current language, opening the list of all of them.
class LangMenu extends StatelessWidget {
  const LangMenu({super.key});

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
            style: small(size: 12, spacing: .1),
          ),
          const Icon(Icons.expand_more, size: 18, color: green),
        ],
      ),
    ),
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
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(t('load_error'), textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          ActionButton(t('retry'), onPressed: app.reload),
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
            children: [HomeTab(), ExploreTab(), NewsTab(), MineTab()],
          ),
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
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: selected ? gold : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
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
        child: Row(
          children: [
            tab(0, Icons.home_outlined, t('tab_home')),
            tab(1, Icons.search, t('restaurants')),
            cell(
              Icons.calendar_today_outlined,
              t('book'),
              () => openBooking(context),
              primary: true,
            ),
            tab(2, Icons.newspaper_outlined, t('offers')),
            tab(3, Icons.bookmark_border, t('tab_mine')),
          ],
        ),
      ),
    );
  }
}
