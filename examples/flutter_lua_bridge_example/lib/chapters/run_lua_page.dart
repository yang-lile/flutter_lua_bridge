// Chapter 1: run a Lua file and read what it leaves in its globals.
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'chapter_page.dart';

const _asset = 'assets/lua/chapters/config.lua';

/// Runs `lua/src/chapters/config.lua` and returns what Dart read from it,
/// one line per value.
Future<List<String>> readConfig() async {
  final source = await rootBundle.loadString(_asset);
  // What the script prints arrives here instead of the standard output.
  final printed = <String>[];
  final lua = LuaRuntime.create(onPrint: printed.add);
  try {
    lua.run(source, name: '@$_asset');

    // Strings, integers and booleans arrive as Dart values.
    final shopName = lua['shop_name'] as String;
    final pageSize = lua['page_size'] as int;

    // A table is a handle into Lua; toDart() copies it into a List or a Map.
    final tags = (lua['tags'] as LuaTable).toDart();
    final shipping = (lua['shipping'] as LuaTable).toDart();

    // A function is a handle too. call() returns every value Lua returns.
    final greeting = lua['greeting'] as LuaFunction;
    final first = greeting.call(['Ada', 1]).single;
    final again = greeting.call(['Ada', 3]).single;

    // A long array of numbers crosses as one block in both directions.
    final prices = Float64List.fromList([10, 12, 14, 13, 15, 18]);
    final average = lua['moving_average'] as LuaFunction;
    final smoothed = (average.call([prices, 3]).single as LuaTable)
        .toFloat64List();

    // A Lua string that is not text arrives as bytes.
    final record = lua['order_record'] as LuaFunction;
    final order = ByteData.sublistView(luaBytes(record.call([7, 99.5]).single));

    // A failure says in which chunk and on which line it was raised.
    String where;
    try {
      lua.run('local total = 0\nreturn total +', name: '=draft.lua');
      where = 'no error';
    } on LuaBridgeException catch (error) {
      where = '${error.source}:${error.line}';
    }

    return [
      'shop_name = $shopName',
      'page_size = $pageSize',
      'tags = $tags',
      'shipping = $shipping',
      'name_bytes = ${lua['name_bytes']}, '
          'name_characters = ${lua['name_characters']}',
      'moving_average(prices, 3) = $smoothed',
      'order_record(7, 99.5) = ${order.lengthInBytes} bytes: '
          'id ${order.getUint32(0, Endian.little)}, '
          'total ${order.getFloat64(4, Endian.little)}',
      'printed = ${printed.map((line) => line.replaceAll('\t', ' | '))}',
      'a syntax error in draft.lua is at $where',
      'greeting("Ada", 1) = $first',
      'greeting("Ada", 3) = $again',
    ];
  } finally {
    lua.close();
  }
}

class RunLuaPage extends StatefulWidget {
  const RunLuaPage({super.key});

  @override
  State<RunLuaPage> createState() => _RunLuaPageState();
}

class _RunLuaPageState extends State<RunLuaPage> {
  List<String>? _lines;
  String? _error;

  Future<void> _run() async {
    try {
      final lines = await readConfig();
      setState(() {
        _lines = lines;
        _error = null;
      });
    } on LuaBridgeException catch (e) {
      setState(() => _error = '${e.message}\n${e.traceback}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ChapterPage(
      title: l10n.chapter1Title,
      intro: l10n.chapter1Intro,
      luaAssets: const [_asset],
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _run,
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.run),
          ),
        ),
        if (_lines case final lines?) ResultText(lines.join('\n')),
        if (_error case final error?) ResultText(error, error: true),
      ],
    );
  }
}
