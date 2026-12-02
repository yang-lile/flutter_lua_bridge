// A typed contract on a background isolate: the reference for running a
// script that the app cannot fully trust or test, such as one delivered by
// a server.
//
// A generated client belongs to a LuaRuntime, and a runtime to one isolate.
// A LuaWorker is such a runtime on another isolate; its calls carry plain
// data only. So the client is created inside the worker, next to the Lua
// code, and this class carries the arguments and the result across:
//
//   UI isolate                         worker isolate
//   CalculatorWorker.calculate(input)
//     worker.call('calculate', ...) ─▶ Dart function `calculate`
//                                        DynamicLuaApiClient.calculate(input)
//                                          Lua: dynamic_lua.calculate
//                                        the result is checked against the
//                                        contract here
//     CalculationResult             ◀─ plain values
//
// What this gives over a client on the UI isolate: a script that loops is
// stopped by the timeout, a slow one does not freeze the UI, and the memory
// limit applies to this script alone.
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

import '../bridge/scenarios.dart';

/// [DynamicLuaApi] in a [LuaWorker].
class CalculatorWorker {
  CalculatorWorker._(this._worker);

  /// Starts a worker and loads [source] as the module `dynamic_lua` there.
  /// Throws [LuaBridgeException] if the script does not load or does not
  /// implement the contract.
  static Future<CalculatorWorker> spawn(String source) async =>
      CalculatorWorker._(
        await LuaWorker.spawn(
          setup: _setup(source),
          memoryLimit: 8 << 20,
          debugName: 'calculator',
        ),
      );

  /// Runs in the worker isolate. A function of its own, so that the closure
  /// sent to the isolate holds [source] and nothing else.
  static LuaWorkerSetup _setup(String source) => (lua) {
    final client = DynamicLuaApiClient.load(runtime: lua, source: source);
    // The entry point for LuaWorker.call: a Dart function, global in the
    // worker's runtime, that makes the typed call.
    lua['calculate'] = lua.function((arguments) {
      final [base as int, multiplier as int, add as int, operation as String] =
          arguments;
      try {
        final result = client.calculate(
          CalculationInput(
            base: base,
            multiplier: multiplier,
            add: add,
            operation: operation,
          ),
        );
        return LuaValues([true, result.value, result.implementation]);
      } on LuaBridgeException catch (error) {
        // Thrown from here, the failure would reach the other isolate as
        // "a Dart function failed" (LuaStatus.host) with this exception as
        // text. Sent as values, it arrives as what it is.
        return LuaValues([
          false,
          error.status.name,
          error.message,
          error.traceback,
          if (error is LuaTypeException) ...[
            error.path,
            error.expected,
            switch (error.actual) {
              final Object? value when value is num? || value is bool => value,
              final value => '$value',
            },
          ],
        ]);
      }
    });
  };

  final LuaWorker _worker;

  /// Throws [LuaBridgeException] with the status the client in the worker
  /// gave it, or with [LuaStatus.interrupted] when the script ran longer
  /// than [timeout]. The worker stays usable after either.
  Future<CalculationResult> calculate(
    CalculationInput input, {
    Duration timeout = const Duration(milliseconds: 500),
  }) async {
    final reply = await _worker.call('calculate', [
      input.base,
      input.multiplier,
      input.add,
      input.operation,
    ], timeout: timeout);
    switch (reply) {
      case [true, final int value, final String implementation]:
        return CalculationResult(value: value, implementation: implementation);
      case [
        false,
        _,
        _,
        _,
        final String path,
        final String expected,
        final actual,
      ]:
        throw LuaTypeException(path, expected, actual);
      case [
        false,
        final String status,
        final String message,
        final String traceback,
      ]:
        throw LuaBridgeException(
          message,
          status: LuaStatus.values.byName(status),
          traceback: traceback,
        );
      default:
        throw StateError('unexpected reply from the worker: $reply');
    }
  }

  Future<void> close() => _worker.close();
}
