import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:test/test.dart';

import 'fixtures/failures.dart';

const implementation = '''
local bridge = require("failures_bridge")
return bridge.bindHalverApi({
  half = function(value)
    if value < 0 then error("negative input", 0) end
    if value == 1 then return "not a number" end
    return value // 2
  end,
  move = function(point, by)
    if by == 0 then return { x = point.x } end
    return { x = point.x + by, y = point.y + by }
  end,
  ping = function() end,
  -- Waits for the asynchronous ClockApi, written as plain calls.
  halfLater = function(value)
    local clock = bridge.getClockApi()
    local later = clock.later(value)
    clock.tick()
    if later < 0 then error("negative input", 0) end
    if later == 1 then return "not a number" end
    return later // 2
  end,
  syncWait = function(value) return bridge.getClockApi().later(value) end,
})
''';

/// Answers after a real wait; 99 fails.
class Clock implements ClockApi {
  int ticks = 0;

  @override
  Future<int> later(int value) => Future.delayed(
    const Duration(milliseconds: 1),
    () => value == 99 ? throw StateError('clock broke') : value,
  );

  @override
  Future<void> tick() async => ticks++;
}

void main() {
  late LuaRuntime lua;
  late Clock clock;
  // The client is used through the interface it implements.
  late Halver api;
  setUp(() {
    lua = LuaRuntime.create();
    clock = Clock();
    registerClockApi(clock, runtime: lua);
    api = HalverApiClient.load(runtime: lua, source: implementation);
  });
  tearDown(() => lua.close());

  test('methods return the declared types', () async {
    expect(api.half(10), 5);
    expect(api.move(const Point(1, 2), 3).y, 5);
    api.ping();
    expect(await api.halfLater(10), 5);
    expect(clock.ticks, 1);
  });

  test('an error raised by Lua has the message and the traceback', () {
    expect(
      () => api.half(-1),
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.message, 'message', 'negative input')
            .having((e) => e.status, 'status', LuaStatus.runtime)
            // The traceback names the module and the line of the error.
            .having((e) => e.traceback, 'traceback', contains('halver'))
            .having(
              (e) => '$e',
              'toString',
              startsWith('LuaBridgeException (runtime): negative input'),
            ),
      ),
    );
  });

  test('a result of the wrong type names the path and both types', () {
    expect(
      () => api.half(1),
      throwsA(
        isA<LuaTypeException>()
            .having((e) => e.status, 'status', LuaStatus.type)
            .having((e) => e.path, 'path', 'HalverApi.half.result')
            .having((e) => e.expected, 'expected', 'Lua integer')
            .having((e) => e.actual, 'actual', 'not a number'),
      ),
    );
    // A missing field of a data class.
    expect(
      () => api.move(const Point(1, 2), 0),
      throwsA(
        isA<LuaTypeException>().having(
          (e) => e.path,
          'path',
          'HalverApi.move.result.y',
        ),
      ),
    );
  });

  test('asynchronous methods return futures that throw', () async {
    await expectLater(
      api.halfLater(-1),
      throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.message,
          'message',
          'negative input',
        ),
      ),
    );
    await expectLater(api.halfLater(1), throwsA(isA<LuaTypeException>()));
    // A failed Dart future is an error at the Lua call; the Dart error
    // itself is the cause.
    await expectLater(
      api.halfLater(99),
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.status, 'status', LuaStatus.host)
            .having((e) => e.cause, 'cause', isA<StateError>()),
      ),
    );
  });

  test('a synchronous method cannot wait for an asynchronous Dart API', () {
    expect(
      () => api.syncWait(4),
      throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.message,
          'message',
          contains('runs synchronously'),
        ),
      ),
    );
  });

  test('one table can implement several interfaces', () {
    // Binding does not change the table, so nothing prevents it.
    lua.loadModule(
      'shared',
      source:
          'return { half = function(value) return value // 2 end, '
          'move = function(point) return point end, ping = function() end, '
          'halfLater = function(value) return value end, '
          'syncWait = function(value) return value end }',
    );
    const bind =
        'return require("failures_bridge").bindHalverApi(require("shared"))';
    expect(HalverApiClient.load(runtime: lua, source: bind).half(8), 4);
    expect(HalverApiClient.load(runtime: lua, source: bind).half(8), 4);
  });

  test('a module without one of the methods is rejected when it loads', () {
    expect(
      () => HalverApiClient.load(
        runtime: lua,
        source: 'return require("failures_bridge").bindHalverApi({})',
      ),
      throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.message,
          'message',
          contains('HalverApi.half is missing'),
        ),
      ),
    );
  });
}
