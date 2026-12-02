// lib/chapters/typed_worker.dart: a generated client in a LuaWorker gives
// the UI isolate typed results and the failures of the client.
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_example/bridge/scenarios.dart';
import 'package:flutter_lua_bridge_example/chapters/typed_worker.dart';
import 'package:flutter_test/flutter_test.dart';

const input = CalculationInput(
  base: 7,
  multiplier: 3,
  add: 2,
  operation: 'affine',
);

/// A delivered implementation of DynamicLuaApi whose `calculate` is [body].
String script(String body) =>
    'return require("scenarios_bridge").bindDynamicLuaApi({\n'
    '  calculate = function(input)\n$body\n  end,\n})';

void main() {
  Future<CalculatorWorker> spawn(String body) async {
    final worker = await CalculatorWorker.spawn(script(body));
    addTearDown(worker.close);
    return worker;
  }

  Future<LuaBridgeException> failure(String body) async {
    final worker = await spawn(body);
    try {
      await worker.calculate(input);
    } on LuaBridgeException catch (error) {
      // The worker is still usable: the same failure again, not a hang.
      await expectLater(
        worker.calculate(input),
        throwsA(isA<LuaBridgeException>()),
      );
      return error;
    }
    fail('the call did not fail');
  }

  test('a call returns the typed result', () async {
    final worker = await spawn(
      'return { value = input.base * input.multiplier + input.add,\n'
      '  implementation = input.operation }',
    );
    final result = await worker.calculate(input);
    expect(result.value, 23);
    expect(result.implementation, 'affine');
  });

  test(
    'a value of the wrong type is a LuaTypeException with its path',
    () async {
      final error = await failure(
        'return { value = "seven", implementation = "x" }',
      );
      expect(error, isA<LuaTypeException>());
      error as LuaTypeException;
      expect(error.status, LuaStatus.type);
      expect(error.path, 'DynamicLuaApi.calculate.result.value');
      expect(error.actual, 'seven');
    },
  );

  test('a Lua error keeps its status, message and traceback', () async {
    final error = await failure('error("boom")');
    expect(error.status, LuaStatus.runtime);
    expect(error.message, contains('boom'));
    expect(error.traceback, contains('dynamic_lua.calculate'));
  });

  test('a script that never returns is stopped by the timeout', () async {
    final error = await failure('while true do end');
    expect(error.status, LuaStatus.interrupted);
  });

  test('a script that does not implement the contract fails to start', () {
    expect(
      CalculatorWorker.spawn(
        'return require("scenarios_bridge").bindDynamicLuaApi({})',
      ),
      throwsA(
        isA<LuaBridgeException>().having(
          (error) => error.message,
          'message',
          contains('DynamicLuaApi.calculate is missing'),
        ),
      ),
    );
  });
}
