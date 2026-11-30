import 'dart:io';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_lua_bridge_example/bridge/scenarios.dart';

import 'scenario_test_helpers.dart';

class ScenarioHost implements ScenarioHostApi {
  @override
  int clamp(int value, int minimum, int maximum) =>
      value.clamp(minimum, maximum).toInt();

  @override
  String label(String name) => 'host:$name';

  @override
  Future<int> fetchBonus(String operation) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (operation == 'offline') throw StateError('no connection');
    return operation.length;
  }
}

void main() {
  testWidgets('Lua calls pre-registered Dart host functions', (tester) async {
    final lua = newRuntime();
    try {
      registerScenarioHostApi(ScenarioHost(), runtime: lua);
      final api = DartHostLuaApiClient.load(
        runtime: lua,
        source: await source('dart_host.lua'),
      );
      expectResult(
        api.calculate(input()),
        value: 23,
        implementation: 'host:dart-host',
      );
      expectResult(
        api.calculate(input(base: 50)),
        value: 100,
        implementation: 'host:dart-host',
      );
    } finally {
      lua.close();
    }
  });

  test('Lua waits for an asynchronous Dart host function', () async {
    final lua = newRuntime();
    addTearDown(lua.close);
    registerScenarioHostApi(ScenarioHost(), runtime: lua);
    final api = DartHostLuaApiClient.load(
      runtime: lua,
      source: await File('assets/lua/dart_host.lua').readAsString(),
    );

    // 7 * 3 + 2, and a bonus of 6 for 'affine'.
    expectResult(
      await api.calculateWithBonus(input()),
      value: 29,
      implementation: 'host:dart-host',
    );
    // Two calls wait at the same time.
    final results = await Future.wait([
      api.calculateWithBonus(input(base: 1)),
      api.calculateWithBonus(input(base: 2)),
    ]);
    expectResult(results[0], value: 11, implementation: 'host:dart-host');
    expectResult(results[1], value: 14, implementation: 'host:dart-host');

    // A failed future is an error at the Lua call.
    final failed = await api.calculateWithBonus(input(operation: 'offline'));
    expect(
      failed,
      isA<LuaFailure<CalculationResult>>().having(
        (failure) => failure.message,
        'message',
        contains('no connection'),
      ),
    );
  });
}
