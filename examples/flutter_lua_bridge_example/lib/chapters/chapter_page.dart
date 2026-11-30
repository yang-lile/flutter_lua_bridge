import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The layout of a chapter: what it shows, the demo, and the Lua sources it
/// runs, read from the app's assets.
class ChapterPage extends StatelessWidget {
  const ChapterPage({
    super.key,
    required this.title,
    required this.intro,
    required this.luaAssets,
    required this.children,
  });

  final String title;
  final String intro;

  /// The Lua files of the chapter, shown below the demo.
  final List<String> luaAssets;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(intro, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          ...children,
          const SizedBox(height: 16),
          for (final asset in luaAssets)
            ExpansionTile(
              title: Text('${l10n.luaSource}: ${asset.split('/').last}'),
              subtitle: Text(asset),
              children: [LuaSource(asset: asset)],
            ),
        ],
      ),
    );
  }
}

/// The text of a Lua asset.
class LuaSource extends StatelessWidget {
  const LuaSource({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: rootBundle.loadString(asset),
    builder: (context, snapshot) => Container(
      width: double.infinity,
      color: Colors.grey.shade100,
      padding: const EdgeInsets.all(12),
      child: SelectableText(
        snapshot.data ?? '',
        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
      ),
    ),
  );
}

/// A demo's result, or its error in red.
class ResultText extends StatelessWidget {
  const ResultText(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: SelectableText(
      text,
      style: TextStyle(
        fontFamily: 'monospace',
        color: error ? Colors.red : null,
      ),
    ),
  );
}
