// Chapter 2: Lua calls Dart functions, including one that returns a Future.
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'chapter_page.dart';

const _asset = 'assets/lua/chapters/host_functions.lua';

/// Stands for a server: user 404 does not exist.
Future<Map<String, Object?>> fetchUser(int id) async {
  await Future<void>.delayed(const Duration(milliseconds: 800));
  if (id == 404) throw StateError('user $id not found');
  return {'name': 'User $id', 'level': id, 'balance': 12345 * id};
}

/// Runs `lua/src/chapters/host_functions.lua` for user [id] and returns the
/// text it builds, in [language] (`zh` or `en`).
Future<String> describeUser(int id, {String language = 'zh'}) async {
  final source = await rootBundle.loadString(_asset);
  final lua = LuaRuntime.create();
  try {
    // A Dart function that returns at once.
    lua['format_price'] = lua.function((args) {
      final cents = args.single as int;
      return '¥${(cents / 100).toStringAsFixed(2)}';
    });
    // A Dart function that returns a Future. The Map becomes a Lua table.
    lua['fetch_user'] = lua.function((args) => fetchUser(args.single as int));

    // callAsync, not call: Lua can wait for a Future only in code that Dart
    // runs asynchronously.
    final chunk = lua.load(source, name: '@$_asset');
    final results = await chunk.callAsync([id, language]);
    return results.single as String;
  } finally {
    lua.close();
  }
}

class DartFunctionsPage extends StatefulWidget {
  const DartFunctionsPage({super.key});

  @override
  State<DartFunctionsPage> createState() => _DartFunctionsPageState();
}

class _DartFunctionsPageState extends State<DartFunctionsPage> {
  bool _waiting = false;
  String? _result;
  String? _error;

  Future<void> _run(int id) async {
    final language = AppLocalizations.of(context)!.localeName;
    setState(() {
      _waiting = true;
      _result = null;
      _error = null;
    });
    try {
      final text = await describeUser(id, language: language);
      if (mounted) setState(() => _result = text);
    } on LuaBridgeException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ChapterPage(
      title: l10n.chapter2Title,
      intro: l10n.chapter2Intro,
      luaAssets: const [_asset],
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final id in const [1, 3, 404])
              FilledButton.tonal(
                onPressed: _waiting ? null : () => _run(id),
                child: Text('fetch_user($id)'),
              ),
          ],
        ),
        if (_waiting)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_result case final result?) ResultText(result),
        if (_error case final error?) ResultText(error, error: true),
      ],
    );
  }
}
