// What the bridge costs: starting a runtime, a call in each direction,
// copying data across, waiting for a Future, and a LuaWorker.
//
//   fvm flutter test benchmark/core_benchmark.dart
import 'dart:typed_data';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_benchmarks/report.dart';
import 'package:flutter_test/flutter_test.dart';

/// A display list of [n] shapes, as a canvas script returns each frame.
const _shapes = '''
function shapes(n)
  local list = {}
  for i = 1, n do
    list[i] = { op = "circle", x = i * 1.5, y = i * 0.5, r = 4, color = 0xff00aaff }
  end
  return list
end
function ramp(n)
  local list = {}
  for i = 1, n do list[i] = i * 0.5 end
  return list
end
function count(list) return #list end
function add(a, b) return a + b end
function echo(value) return value end
''';

/// Calls in one measured run, so that one call is far above the clock's
/// resolution.
const _calls = 1000;

void main() {
  final report = Report('core');

  test('runtime', () {
    report.add(
      'runtime.create_close',
      measure(() => LuaRuntime.create().close()),
    );
    final lua = LuaRuntime.create();
    addTearDown(lua.close);
    report.add('run.small_chunk', measure(() => lua.run('return 1 + 1')));
    report.add('run.define_functions', measure(() => lua.run(_shapes)));
  });

  test('time limit', () {
    // What reading the clock at every interruption check costs: the same
    // loop of a million iterations without and with a limit.
    final lua = LuaRuntime.create();
    addTearDown(lua.close);
    final loop = lua.load(
      'local n = 0 for i = 1, 1000000 do n = n + i % 7 end return n',
    );
    report.add('vm.loop_1m', measure(loop.call, rounds: 30, warmup: 5));
    lua.timeLimit = const Duration(seconds: 10);
    report.add(
      'vm.loop_1m_time_limit',
      measure(loop.call, rounds: 30, warmup: 5),
    );
  });

  test('calls', () {
    final lua = LuaRuntime.create();
    addTearDown(lua.close);
    lua.run(_shapes);

    // Dart calls Lua.
    final add = lua['add'] as LuaFunction;
    report.add(
      'call.dart_to_lua',
      measure(() {
            for (var i = 0; i < _calls; i++) {
              add.call([i, 1]);
            }
          }) /
          _calls,
    );

    // Lua calls Dart.
    lua['host_add'] = lua.function(
      (args) => (args[0] as int) + (args[1] as int),
    );
    final loop =
        lua.run('''
          return function(n)
            local sum = 0
            for i = 1, n do sum = host_add(sum, i) end
            return sum
          end
        ''').single
            as LuaFunction;
    report.add('call.lua_to_dart', measure(() => loop.call([_calls])) / _calls);
  });

  test('data', () {
    final lua = LuaRuntime.create();
    addTearDown(lua.close);
    lua.run(_shapes);
    final shapes = lua['shapes'] as LuaFunction;
    final count = lua['count'] as LuaFunction;
    final echo = lua['echo'] as LuaFunction;

    for (final n in [10, 100, 1000]) {
      // Lua builds the table, Dart copies it into Lists and Maps.
      report.add(
        'data.lua_to_dart.$n',
        measure(() {
          final table = shapes.call([n]).single as LuaTable;
          table.toDart();
          table.release();
        }),
      );
      // Dart passes Lists and Maps, Lua receives a table.
      final list = [
        for (var i = 0; i < n; i++)
          {
            'op': 'circle',
            'x': i * 1.5,
            'y': i * 0.5,
            'r': 4,
            'color': 0xff00aaff,
          },
      ];
      report.add('data.dart_to_lua.$n', measure(() => count.call([list])));
    }

    // 10000 numbers, as the points of a chart or the samples of a signal:
    // value by value, then as one block.
    const samples = 10000;
    final ramp =
        (lua['ramp'] as LuaFunction).call([samples]).single as LuaTable;
    report.add('data.numbers.lua_to_dart.by_value', measure(ramp.toDart));
    report.add('data.numbers.lua_to_dart.block', measure(ramp.toFloat64List));
    final plain = List<double>.generate(samples, (i) => i * 0.5);
    final typed = Float64List.fromList(plain);
    report.add(
      'data.numbers.dart_to_lua.by_value',
      measure(() => count.call([plain])),
    );
    report.add(
      'data.numbers.dart_to_lua.block',
      measure(() => count.call([typed])),
    );

    final text = 'Lua 字符串 ' * 10000; // About 140 KB of UTF-8.
    report.add(
      'data.string_round_trip.140kb',
      measure(() => echo.call([text])),
    );
  });

  test('futures', () async {
    final lua = LuaRuntime.create();
    addTearDown(lua.close);
    lua['later'] = lua.function((args) async => args.single);
    final chunk = lua.load('return later(...)');
    // One call that waits for a Future which is already complete: the cost
    // of suspending and resuming Lua, not of the work it waits for.
    report.add(
      'async.await_future',
      await measureAsync(() => chunk.callAsync([1])),
    );
  });

  test('worker', () async {
    report.add(
      'worker.spawn_close',
      await measureAsync(
        () async => (await LuaWorker.spawn()).close(),
        rounds: 10,
        warmup: 2,
      ),
    );
    final worker = await LuaWorker.spawn(debugName: 'benchmark');
    addTearDown(worker.close);
    await worker.run(_shapes);
    report.add(
      'worker.call_round_trip',
      await measureAsync(() => worker.call('add', [1, 2])),
    );
    // A frame of a canvas: Lua builds 1000 shapes in the worker, and they
    // arrive here as plain data.
    report.add(
      'worker.call_1000_shapes',
      await measureAsync(() => worker.call('shapes', [1000])),
    );
    // 10000 numbers out of the worker: value by value, then as one block.
    report.add(
      'worker.call_10000_numbers.by_value',
      await measureAsync(() => worker.call('ramp', [10000])),
    );
    report.add(
      'worker.call_10000_numbers.block',
      await measureAsync(
        () => worker.call('ramp', [10000], numbers: LuaWorkerNumbers.float64),
      ),
    );
  });

  tearDownAll(() {
    final slower = report.finish();
    if (slower.isNotEmpty) fail('Slower than the baseline allows: $slower');
  });
}
