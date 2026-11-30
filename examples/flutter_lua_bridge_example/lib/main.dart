import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'chapters/chapters.dart';
import 'l10n/app_localizations.dart';
import 'l10n/delegates.dart';
import 'ui/gallery.dart';

void main() {
  runApp(const MyApp());
}

/// The example app: a list of chapters, from running a Lua file to a whole
/// game. See README.md.
class MyApp extends StatefulWidget {
  const MyApp({super.key, this.remoteCache});

  /// The cache directory of chapter 7; tests give a temporary one.
  final Directory? remoteCache;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const List<Locale> _localeOptions = [Locale('zh'), Locale('en')];

  Locale _locale = const Locale('zh');

  void _setLocale(Locale locale) {
    setState(() => _locale = locale);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: _locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Chapters 6 and 7: Lua screens and the remote bundle page.
      onGenerateRoute: (settings) =>
          galleryRoute(settings, remoteCache: widget.remoteCache),
      home: HomePage(
        localeOptions: _localeOptions,
        currentLocale: _locale,
        onLocaleChanged: _setLocale,
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final List<Locale> localeOptions;
  final Locale currentLocale;
  final ValueChanged<Locale> onLocaleChanged;

  const HomePage({
    super.key,
    required this.localeOptions,
    required this.currentLocale,
    required this.onLocaleChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static String _localeLabel(Locale locale) {
    return switch (locale.languageCode) {
      'zh' => '中文',
      'en' => 'English',
      _ => locale.languageCode,
    };
  }

  void _open(Chapter chapter) {
    if (chapter.page case final page?) {
      Navigator.push(context, MaterialPageRoute(builder: page));
    } else {
      Navigator.pushNamed(context, chapter.route!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          PopupMenuButton<Locale>(
            icon: const Icon(Icons.language),
            tooltip: l10n.switchLanguage,
            initialValue: widget.currentLocale,
            onSelected: widget.onLocaleChanged,
            itemBuilder: (context) => widget.localeOptions
                .map(
                  (locale) => PopupMenuItem(
                    value: locale,
                    child: Text(_localeLabel(locale)),
                  ),
                )
                .toList(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.all(4),
            child: Text(l10n.homeIntro, style: theme.textTheme.bodyLarge),
          ),
          for (final (index, chapter) in chapters.indexed)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(chapter.title(l10n)),
                subtitle: Text(
                  '${chapter.summary(l10n)}\n'
                  '${l10n.chapterFiles}: ${chapter.files.join(', ')}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(chapter),
              ),
            ),
        ],
      ),
    );
  }
}
