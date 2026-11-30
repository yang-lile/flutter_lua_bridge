// What the bridge costs: starting a runtime, a call in each direction,
// copying data across, waiting for a Future, and a LuaWorker.
//
//   fvm flutter test benchmark/core_benchmark.dart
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
  });

  tearDownAll(() {
    final slower = report.finish();
    if (slower.isNotEmpty) fail('Slower than the baseline allows: $slower');
  });
}
