// Chapter 3: typed contracts. The calls below name no Lua function and read
// no table field by a string: the generated clients do it.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../bridge/basic_api.dart';
import '../bridge/scenario_host.dart';
import '../bridge/scenarios.dart';
import '../l10n/app_localizations.dart';
import 'chapter_page.dart';

/// The operations `lua/src/dynamic_lua.lua` knows, and two that fail:
/// `missing` in Lua, `offline` in the asynchronous Dart host function.
const operations = ['affine', 'double', 'missing', 'offline'];

/// A generated method returns the declared type, or throws a
/// [LuaBridgeException] whose status says what went wrong.
Future<String> _show(FutureOr<CalculationResult> Function() call) async {
  try {
    final value = await call();
    return '${value.value} (${value.implementation})';
  } on LuaBridgeException catch (error) {
    return 'LuaBridgeException (${error.status.name}): ${error.message}';
  }
}

/// Calls every implementation of the scenarios contract with [operation]
/// and returns one line per call.
Future<List<String>> runContracts(String operation) async {
  final input = CalculationInput(
    base: 7,
    multiplier: 3,
    add: 2,
    operation: operation,
  );
  Future<String> source(String name) =>
      rootBundle.loadString('assets/lua/$name.lua');
  // One runtime per implementation, closed at the end.
  final runtimes = <LuaRuntime>[];
  LuaRuntime runtime() {
    final lua = LuaRuntime.create();
    runtimes.add(lua);
    return lua;
  }

  try {
    final pureLua = PureLuaApiClient.load(
      runtime: runtime(),
      source: await source('pure_lua'),
    );
    final pureTeal = PureTealApiClient.load(
      runtime: runtime(),
      source: await source('pure_teal'),
    );
    final dynamicLua = DynamicLuaApiClient.load(
      runtime: runtime(),
      source: await source('dynamic_lua'),
    );
    // The Lua of this one calls Dart: register the host first.
    final hostRuntime = runtime();
    registerScenarioHostApi(ScenarioHost(), runtime: hostRuntime);
    final dartHost = DartHostLuaApiClient.load(
      runtime: hostRuntime,
      source: await source('dart_host'),
    );
    return [
      'PureLuaApi.calculate → '
          '${await _show(() => pureLua.calculate(input))}',
      'PureTealApi.calculate → '
          '${await _show(() => pureTeal.calculate(input))}',
      'DynamicLuaApi.calculate → '
          '${await _show(() => dynamicLua.calculate(input))}',
      'DartHostLuaApi.calculate → '
          '${await _show(() => dartHost.calculate(input))}',
      'DartHostLuaApi.calculateWithBonus → '
          '${await _show(() => dartHost.calculateWithBonus(input))}',
    ];
  } finally {
    for (final lua in runtimes) {
      lua.close();
    }
  }
}

/// `BasicApi.run()` from `lua/src/basic.tl`.
Future<RandomResult> runBasic() async {
  final source = await rootBundle.loadString('assets/lua/basic.lua');
  final lua = LuaRuntime.create();
  try {
    return BasicApiClient.load(runtime: lua, source: source).run();
  } finally {
    lua.close();
  }
}

class ContractsPage extends StatefulWidget {
  const ContractsPage({super.key});

  @override
  State<ContractsPage> createState() => _ContractsPageState();
}

class _ContractsPageState extends State<ContractsPage> {
  String _operation = operations.first;
  List<String>? _lines;
  String? _basic;

  Future<void> _run() async {
    final lines = await runContracts(_operation);
    if (mounted) setState(() => _lines = lines);
  }

  Future<void> _runBasic() async {
    final l10n = AppLocalizations.of(context)!;
    String text;
    try {
      final value = await runBasic();
      text =
          '${l10n.luaVersion} = ${value.luaVersion}\n'
          '${l10n.randomValueA}: ${value.a}\n'
          '${l10n.randomValueB}: ${value.b}';
    } on LuaBridgeException catch (error) {
      text = '$error';
    }
    if (mounted) setState(() => _basic = text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ChapterPage(
      title: l10n.chapter3Title,
      intro: l10n.chapter3Intro,
      luaAssets: const [
        'assets/lua/basic.lua',
        'assets/lua/pure_lua.lua',
        'assets/lua/pure_teal.lua',
        'assets/lua/dynamic_lua.lua',
        'assets/lua/dart_host.lua',
      ],
      children: [
        Card(
          child: ListTile(
            title: Text(l10n.chapter3Smallest),
            subtitle: _basic == null ? null : ResultText(_basic!),
            trailing: IconButton(
              tooltip: l10n.run,
              onPressed: _runBasic,
              icon: const Icon(Icons.play_arrow),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const ResultText('CalculationInput(base: 7, multiplier: 3, add: 2)'),
        Wrap(
          spacing: 8,
          children: [
            for (final operation in operations)
              ChoiceChip(
                label: Text(operation),
                selected: _operation == operation,
                onSelected: (_) => setState(() => _operation = operation),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _run,
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.run),
          ),
        ),
        if (_lines case final lines?) ResultText(lines.join('\n')),
      ],
    );
  }
}
