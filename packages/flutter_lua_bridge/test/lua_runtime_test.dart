// The general-purpose side of LuaRuntime. tool/test_lua_versions.sh runs this
// file against every bundled Lua release and sets FLB_EXPECT_LUA_VERSION so a
// build of the wrong release cannot pass unnoticed.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:test/test.dart';

void main() {
  late LuaRuntime lua;
  setUp(() => lua = LuaRuntime.create());
  tearDown(() => lua.close());

  test('reports the Lua release the hook was asked to build', () {
    final version = LuaRuntime.luaVersion;
    expect(version, anyOf(503, 504, 505));
    expect(LuaRuntime.luaRelease, startsWith('Lua 5.${version % 100}.'));
    final expected = Platform.environment['FLB_EXPECT_LUA_VERSION'];
    if (expected != null && expected.isNotEmpty) {
      expect(LuaRuntime.luaRelease, startsWith('Lua $expected'));
    }
    expect(lua.eval('return _VERSION'), 'Lua 5.${version % 100}');
  });

  test('keeps integers, floats, strings and nil apart', () {
    final values = lua.run("return 1, 1.5, 'Lua 中文', true, nil, 2^53");
    expect(values, [1, 1.5, 'Lua 中文', true, null, 9007199254740992.0]);
    expect(values[0], isA<int>());
    expect(values[5], isA<double>());
  });

  test('reads and writes globals', () {
    lua['answer'] = 42;
    lua['config'] = {
      'name': 'demo',
      'tags': ['a', 'b'],
    };
    expect(lua['answer'], 42);
    expect(lua.eval('return config.name .. #config.tags'), 'demo2');
    expect(lua['missing'], isNull);
    expect(lua.globals['answer'], 42);
  });

  test('tables are handles with table semantics', () {
    final table = lua.eval('return {10, 20, 30, name = "t"}')! as LuaTable;
    expect(table.length, 3);
    expect(table[2], 20);
    expect(table['name'], 't');
    table['name'] = 'renamed';
    table[4] = 40;
    expect(table.sequence, [10, 20, 30, 40]);
    expect(table.entries, {1: 10, 2: 20, 3: 30, 4: 40, 'name': 'renamed'});
    lua['t'] = table;
    expect(lua.eval('return t.name'), 'renamed');
    expect(table.sameAs(lua['t']! as LuaTable), isTrue);

    final made = lua.table({'x': 1});
    made.metatable = lua.table({
      '__index': lua.eval('return function(_, k) return k .. "!" end'),
    });
    expect(made['x'], 1);
    expect(made['y'], 'y!');
    expect(made.get('y', raw: true), isNull);
  });

  test('copies a table to plain Dart data', () {
    final table =
        lua.eval(
              'return {id = "a", stats = {hp = 10, rate = 0.5}, '
              'tags = {"x", "y"}, empty = {}}',
            )!
            as LuaTable;
    expect(table.toDart(), {
      'id': 'a',
      'stats': {'hp': 10, 'rate': 0.5},
      'tags': ['x', 'y'],
      'empty': <Object, Object?>{},
    });
    final cyclic = lua.eval('local t = {} t.t = t return t')! as LuaTable;
    expect(
      cyclic.toDart,
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.status, 'status', LuaStatus.argument)
            .having((e) => e.message, 'message', contains('cyclic')),
      ),
    );
  });

  test('arrays of numbers cross as one block', () {
    lua.run('''
      function describe(t)
        return #t, math.type(t[1]), t[#t]
      end
      function ramp(n, step)
        local t = {}
        for i = 1, n do t[i] = i * step end
        return t
      end
    ''');
    final describe = lua['describe']! as LuaFunction;
    final ramp = lua['ramp']! as LuaFunction;

    // Dart -> Lua: a typed list is an ordinary table of floats or integers.
    expect(
      describe.call([
        Float64List.fromList([0.5, 1.5, 2.5]),
      ]),
      [3, 'float', 2.5],
    );
    expect(
      describe.call([
        Float32List.fromList([0.5, 2]),
      ]),
      [2, 'float', 2.0],
    );
    expect(
      describe.call([
        Int64List.fromList([7, -8]),
      ]),
      [2, 'integer', -8],
    );
    expect(
      describe.call([
        Int32List.fromList([7, -8, 9]),
      ]),
      [3, 'integer', 9],
    );
    expect(
      describe.call([
        Uint16List.fromList([65535]),
      ]),
      [1, 'integer', 65535],
    );
    expect(describe.call([Float64List(0)]), [0, null, null]);
    // Bytes stay a Lua string.
    lua['bytes'] = Uint8List.fromList([1, 2]);
    expect(lua.eval('return type(bytes)'), 'string');
    // Nested in other data, stored in a table, and far above the limit of a
    // copy by value.
    lua['series'] = {
      'x': Float64List.fromList([1, 2]),
      'n': Int32List(3),
    };
    expect(lua.eval('return series.x[2] + #series.n'), 5.0);
    final big = Float64List(300000)..[299999] = 4.25;
    expect(describe.call([big]), [300000, 'float', 4.25]);

    // Lua -> Dart.
    final floats = ramp.call([4, 0.5]).single! as LuaTable;
    expect(floats.toFloat64List(), isA<Float64List>());
    expect(floats.toFloat64List(), [0.5, 1.0, 1.5, 2.0]);
    final integers = ramp.call([300000, 2]).single! as LuaTable;
    final copied = integers.toInt64List();
    expect(copied, isA<Int64List>());
    expect(copied.length, 300000);
    expect(copied.last, 600000);
    expect(integers.toFloat64List().last, 600000.0);
    expect((lua.eval('return {}')! as LuaTable).toFloat64List(), isEmpty);
    expect((lua.eval('return {2.0, 3}')! as LuaTable).toInt64List(), [2, 3]);
    // The copy is the caller's: Lua does not see a change to it.
    copied[0] = -1;
    expect(integers[1], 2);

    Matcher refuses(String text) => throwsA(
      isA<LuaBridgeException>()
          .having((e) => e.status, 'status', LuaStatus.argument)
          .having((e) => e.message, 'message', contains(text)),
    );
    expect(floats.toInt64List, refuses('element 1 is not an integer'));
    final mixed = lua.eval('return {1, "2", 3}')! as LuaTable;
    expect(mixed.toFloat64List, refuses('element 2 is a string'));
    expect(mixed.toInt64List, refuses('element 2 is a string'));
    // The runtime is still usable.
    expect(lua.eval('return 1 + 1'), 2);
  });

  test('calls Lua functions with every result', () {
    final divmod =
        lua.eval('return function(a, b) return a // b, a % b end')!
            as LuaFunction;
    expect(divmod.call([17, 5]), [3, 2]);
    final object =
        lua.eval(
              'return {n = 1, add = function(self, d) return self.n + d end,'
              ' twice = function(x) return x * 2 end}',
            )!
            as LuaTable;
    expect(object.callMethod('add', [4]), [5]);
    expect(object.call('twice', [4]), [8]);
  });

  test('reports syntax and runtime errors with a traceback', () {
    expect(
      () => lua.run('return +', name: '=broken'),
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.status, 'status', LuaStatus.syntax)
            .having((e) => e.message, 'message', contains('broken:1:')),
      ),
    );
    expect(
      () => lua.run("local function f() error('boom') end f()"),
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.status, 'status', LuaStatus.runtime)
            .having((e) => e.message, 'message', contains('boom'))
            .having((e) => e.traceback, 'traceback', contains('traceback')),
      ),
    );
    expect(lua.eval('return 1'), 1);
  });

  test('an error says in which chunk and on which line it was raised', () {
    LuaBridgeException failure(void Function() body) {
      try {
        body();
      } on LuaBridgeException catch (error) {
        return error;
      }
      fail('no error');
    }

    // A syntax error, as an editor would mark it.
    var error = failure(
      () => lua.run('local x = 1\nreturn +', name: '=config.lua'),
    );
    expect(
      (error.status, error.source, error.line),
      (LuaStatus.syntax, 'config.lua', 2),
    );
    // A runtime error, in a function of another chunk.
    lua.run('function divide(a, b)\n  return a // b\nend', name: '=rules.lua');
    error = failure(
      () => lua.run('\n\nreturn divide(1, 0)', name: '=main.lua'),
    );
    expect((error.source, error.line), ('rules.lua', 2));
    // An error object that is not a string has no position in its message.
    error = failure(
      () => lua.run('\nerror({ code = 7 })', name: '=object.lua'),
    );
    expect((error.source, error.line), ('object.lua', 2));
    // A chunk without a name.
    error = failure(() => lua.run('\n\n\nerror("boom")'));
    expect((error.source, error.line), ('(chunk)', 4));
    // A failure of a Dart function is located where Lua called it.
    lua['fail'] = lua.function((_) => throw StateError('dart'));
    error = failure(() => lua.run('local a = 1\nfail()', name: '=host.lua'));
    expect(
      (error.status, error.source, error.line),
      (LuaStatus.host, 'host.lua', 2),
    );
    // Text that only looks like a position is not taken for one.
    lua['fetch'] = lua.function((_) => throw 'http://host:80: refused');
    error = failure(() => lua.run('\n\nfetch()', name: '=net.lua'));
    expect((error.source, error.line), ('net.lua', 3));
    error = failure(
      () => lua.run('\nerror("job:7: failed", 0)', name: '=job.lua'),
    );
    expect((error.source, error.line), ('job.lua', 2));
    // A time limit: the line that was running.
    lua.timeLimit = const Duration(milliseconds: 20);
    error = failure(() => lua.run('\nwhile true do end', name: '=loop.lua'));
    expect(
      (error.status, error.source, error.line),
      (LuaStatus.interrupted, 'loop.lua', 2),
    );
    lua.timeLimit = null;
    // No Lua code was involved.
    final words = lua.eval('return { "a" }')! as LuaTable;
    error = failure(words.toFloat64List);
    expect((error.source, error.line), (null, null));
  });

  test('print goes to Dart', () {
    final lines = <String>[];
    final printed = <String>[];
    lua.onPrint = lines.add;
    lua.run('''
      print("hello", 1, 2.5, nil, true)
      print()
      print(setmetatable({}, { __tostring = function() return "custom" end }))
      print("bytes", string.char(255))
    ''');
    expect(lines, [
      'hello\t1\t2.5\tnil\ttrue',
      '',
      'custom',
      'bytes\t\u{FFFD}',
    ]);
    // Without a callback, a line goes where the output of the app goes.
    lua.onPrint = null;
    runZoned(
      () => lua.run('print("to the console")'),
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, ['to the console']);
    expect(lines, hasLength(4));
    // Given at creation, and absent without the base library.
    final other = LuaRuntime.create(onPrint: lines.add);
    other.run('print("other")');
    expect(lines.last, 'other');
    other.close();
    final bare = LuaRuntime.create(libraries: LuaLibrary.none);
    expect(bare.eval('return print'), isNull);
    bare.close();
    // A script may still replace print.
    lua.run('print = function() end print("silent")');
    expect(printed, hasLength(1));
  });

  test('Lua calls Dart functions, including re-entrant ones', () {
    lua['add'] = lua.function((args) => (args[0]! as int) + (args[1]! as int));
    lua['split'] = lua.function(
      (args) => LuaValues((args[0]! as String).split(',')),
    );
    lua['twice'] = lua.function((args) => lua.eval('return ${args[0]} * 2'));
    lua['apply'] = lua.function(
      (args) => (args[0]! as LuaFunction).call([args[1]]).first,
    );
    expect(
      lua.run("local a, b, c = split('x,y,z') return add(20, 22), a, b, c"),
      [42, 'x', 'y', 'z'],
    );
    expect(lua.eval('return twice(21)'), 42);
    expect(lua.eval('return apply(function(n) return n + 1 end, 1)'), 2);
  });

  test('a Dart exception is a Lua error and comes back as the cause', () {
    final failure = StateError('from dart');
    lua['fail'] = lua.function((_) => throw failure);
    expect(lua.run('local ok, e = pcall(fail) return ok, type(e), e'), [
      false,
      'string',
      contains('from dart'),
    ]);
    expect(
      () => lua.run('fail()'),
      throwsA(
        isA<LuaBridgeException>()
            .having((e) => e.status, 'status', LuaStatus.host)
            .having((e) => e.cause, 'cause', same(failure))
            .having((e) => e.message, 'message', contains('from dart')),
      ),
    );
  });

  test('Dart objects travel through Lua as userdata', () {
    final type = lua.createClass('Counter');
    type['__index'] = lua.table({
      'value': lua.function(
        (args) => ((args[0]! as LuaUserdata).object! as List<int>).length,
      ),
    });
    final counter = <int>[1, 2, 3];
    lua['counter'] = lua.wrap(counter, type);
    expect(lua.eval('return counter:value()'), 3);
    expect((lua['counter']! as LuaUserdata).object, same(counter));
    expect(lua.eval('return tostring(counter)'), startsWith('Counter'));
  });

  test('host functions that Lua drops are forgotten', () {
    var calls = 0;
    lua['temporary'] = lua.function((_) => calls++);
    lua.run('temporary() temporary = nil');
    lua.collectGarbage();
    lua.collectGarbage();
    expect(calls, 1);
    expect(lua.eval('return temporary'), isNull);
  });

  test('modules: setModule, preload and searchers', () {
    lua.setModule('host.config', {'level': 3});
    expect(lua.eval("return require('host.config').level"), 3);
    lua.preload('lazy', lua.function((args) => lua.table({'name': args[0]})));
    expect(lua.eval("return require('lazy').name"), 'lazy');
    lua.addSearcher(
      lua.function(
        (args) => args[0] == 'found'
            ? lua.function((_) => 'by searcher')
            : '\n\tnot provided by the host',
      ),
    );
    expect(lua.eval("return (require('found'))"), 'by searcher');
    expect(
      () => lua.run("require('absent')"),
      throwsA(isA<LuaBridgeException>()),
    );
    expect(lua.module('host.config'), isA<LuaTable>());
    lua.setModule('host.config', null);
    expect(lua.module('host.config'), isNull);
  });

  test('chunks: environments and binary round trip', () {
    final environment = lua.table({'x': 5});
    expect(lua.load('return x', environment: environment).call(), [5]);
    final bytes = (lua.load('return ... + 1')).dump();
    expect(() => lua.load(bytes), throwsA(isA<LuaBridgeException>()));
    expect(lua.load(bytes, allowBinary: true).call([41]), [42]);
  });

  test('coroutines', () {
    final thread =
        (lua.eval(
                  'return function(a) local b = coroutine.yield(a + 1) '
                  'return a + b end',
                )!
                as LuaFunction)
            .coroutine();
    expect(thread.resume([10]), [11]);
    expect(thread.status, LuaThreadStatus.suspended);
    expect(thread.resume([5]), [15]);
    expect(thread.isDead, isTrue);
  });

  group('asynchronous Dart functions', () {
    LuaFunction function(String code) => lua.eval(code)! as LuaFunction;

    test('read as plain calls in Lua that Dart runs asynchronously', () async {
      final requests = <String>[];
      lua['fetch'] = lua.function((a) {
        final url = a.single! as String;
        requests.add(url);
        return Future.delayed(
          const Duration(milliseconds: 5),
          () => url == '/user' ? 'ana' : 42,
        );
      });
      final results = await function('''return function()
          local user = fetch("/user")
          local ok, score = pcall(fetch, "/score/" .. user)
          return user .. ":" .. score
        end''').callAsync();
      expect(results, ['ana:42']);
      expect(requests, ['/user', '/score/ana']);
    });

    test(
      'several values, and the runtime stays usable while it waits',
      () async {
        final gate = Completer<Object?>();
        lua['pair'] = lua.function(
          (_) => Future.value(const LuaValues([1, 2])),
        );
        lua['wait'] = lua.function((_) => gate.future);
        final a = function(
          'return function() local x, y = pair() return x + y end',
        ).callAsync();
        final b = function('return function() return wait() .. "!" end')
            .callAsync();
        await Future<void>.delayed(Duration.zero);
        expect(lua.eval('return 6 * 7'), 42); // not blocked by the waiting call
        gate.complete('done');
        expect(await Future.wait([a, b]), [
          [3],
          ['done!'],
        ]);
      },
    );

    test(
      'a failed future raises in Lua, with the Dart error as cause',
      () async {
        final error = StateError('offline');
        lua['fetch'] = lua.function((_) => Future<Object?>.error(error));
        expect(
          await function(
            'return function() local ok, e = pcall(fetch) return ok, e end',
          ).callAsync(),
          [false, error.toString()],
        );
        await expectLater(
          function('return function() return fetch() end').callAsync(),
          throwsA(
            isA<LuaBridgeException>()
                .having((e) => e.status, 'status', LuaStatus.host)
                .having((e) => e.cause, 'cause', same(error)),
          ),
        );
      },
    );

    test('Lua that Dart runs synchronously cannot wait', () async {
      lua['fetch'] = lua.function((_) => Future.value(1));
      final notAsync = isA<LuaBridgeException>().having(
        (e) => e.message,
        'message',
        contains('runs synchronously'),
      );
      expect(() => lua.eval('return fetch()'), throwsA(notAsync));
      final thread = function('return function() return fetch() end')
          .coroutine();
      expect(() => thread.resume(), throwsA(notAsync));
      // Nor Lua reached through another Dart function, nor a coroutine that
      // Lua resumes itself: only the code Dart runs asynchronously waits.
      final notHere = isA<LuaBridgeException>().having(
        (e) => e.message,
        'message',
        contains('where Lua cannot wait'),
      );
      lua['through'] = lua.function((a) => (a.single! as LuaFunction).call());
      for (final body in [
        'return through(function() return fetch() end)',
        'return coroutine.wrap(function() return fetch() end)()',
        'table.sort({ 2, 1 }, function(a, b) fetch() return a < b end)',
        'return (("x"):gsub("x", function() return fetch() end))',
      ]) {
        await expectLater(
          function('return function() $body end').callAsync(),
          throwsA(notHere),
          reason: body,
        );
      }
      // Lua can catch the refusal and go on.
      expect(
        await function(
          'return function() return pcall(table.sort, { 2, 1 }, fetch) end',
        ).callAsync(),
        [false, contains('where Lua cannot wait')],
      );
    });

    test('callAsync refuses a function that yields by itself', () async {
      await expectLater(
        function('return function() coroutine.yield(1) end').callAsync(),
        throwsA(isA<StateError>()),
      );
      expect(lua.eval('return 1'), 1);
    });

    test('other calls run while a call waits', () async {
      final gates = <Completer<Object?>>[];
      lua['wait'] = lua.function((_) {
        gates.add(Completer());
        return gates.last.future;
      });
      final wait = function(
        'return function(tag) seen = (seen or "") .. tag return tag .. wait() end',
      );
      final first = wait.callAsync(['a']);
      final second = wait.callAsync(['b']);
      expect(lua.eval('return seen'), 'ab');
      gates[1].complete('2');
      expect(await second, ['b2']);
      gates[0].complete('1');
      expect(await first, ['a1']);
    });

    test('interrupt stops the calls that wait', () async {
      final gate = Completer<Object?>();
      lua['wait'] = lua.function((_) => gate.future);
      final interrupted = throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.status,
          'status',
          LuaStatus.interrupted,
        ),
      );
      // Lua cannot catch it, and its code does not go on.
      final calls = [
        for (var i = 0; i < 2; i++)
          function(
            'return function() local ok = pcall(wait) went_on = true return ok end',
          ).callAsync(),
      ];
      final expectations = [
        for (final call in calls) expectLater(call, interrupted),
      ];
      await Future<void>.delayed(Duration.zero);
      lua.interrupt();
      await Future.wait(expectations);
      // The future fails afterwards: nobody is left to report it to.
      gate.completeError(StateError('late'));
      await Future<void>.delayed(Duration.zero);
      expect(lua.eval('return went_on'), isNull);
      expect(lua.eval('return 1'), 1);
    });

    test('an interrupted call that ends by waiting fails', () async {
      final gate = Completer<Object?>();
      lua['wait'] = lua.function((_) {
        lua.interrupt();
        return gate.future;
      });
      await expectLater(
        function('return function() return wait() end').callAsync(),
        throwsA(
          isA<LuaBridgeException>().having(
            (e) => e.status,
            'status',
            LuaStatus.interrupted,
          ),
        ),
      );
      gate.completeError(StateError('late'));
      await Future<void>.delayed(Duration.zero);
      expect(lua.eval('return 1'), 1);
    });

    test('closing the runtime while a call waits', () async {
      final gate = Completer<Object?>();
      lua['wait'] = lua.function((_) => gate.future);
      final call = function('return function() return wait() end').callAsync();
      final closed = expectLater(call, throwsA(isA<StateError>()));
      await Future<void>.delayed(Duration.zero);
      lua.close();
      // At once: the future never completes.
      await closed;
    });
  });

  group('time limit', () {
    final timedOut = throwsA(
      isA<LuaBridgeException>()
          .having((e) => e.status, 'status', LuaStatus.interrupted)
          .having((e) => e.message, 'message', startsWith('timed out after')),
    );

    test('stops an endless loop and leaves the runtime usable', () {
      expect(lua.timeLimit, isNull);
      lua.timeLimit = const Duration(milliseconds: 20);
      expect(lua.timeLimit, const Duration(milliseconds: 20));
      final watch = Stopwatch()..start();
      expect(() => lua.run('while true do end'), timedOut);
      expect(watch.elapsedMilliseconds, lessThan(2000));
      // Lua cannot catch it.
      expect(
        () => lua.run(
          'while true do pcall(function() while true do end end) end',
        ),
        timedOut,
      );
      // The next call has the whole limit again.
      expect(lua.eval('return 1 + 1'), 2);
      lua.timeLimit = null;
      expect(lua.timeLimit, isNull);
      expect(
        lua.eval('local n = 0 for i = 1, 2000000 do n = n + 1 end return n'),
        2000000,
      );
      expect(() => lua.timeLimit = Duration.zero, throwsArgumentError);
    });

    test('can be given to create', () {
      final limited = LuaRuntime.create(
        timeLimit: const Duration(milliseconds: 20),
      );
      try {
        expect(limited.timeLimit, const Duration(milliseconds: 20));
        expect(() => limited.run('while true do end'), timedOut);
      } finally {
        limited.close();
      }
    });

    test('counts the Dart functions that Lua calls', () {
      lua.timeLimit = const Duration(milliseconds: 20);
      lua['slow'] = lua.function((_) {
        final watch = Stopwatch()..start();
        while (watch.elapsedMilliseconds < 40) {}
        return null;
      });
      // The Dart function ends; the Lua code after it is stopped.
      expect(() => lua.run('slow() while true do end'), timedOut);
    });

    test('set from a Dart function, bounds the running call', () {
      lua['limit'] = lua.function((_) {
        lua.timeLimit = const Duration(milliseconds: 20);
        return null;
      });
      expect(() => lua.run('limit() while true do end'), timedOut);
    });

    test('does not count the time a call waits for a Future', () async {
      lua.timeLimit = const Duration(milliseconds: 50);
      lua['wait'] = lua.function(
        (_) =>
            Future<Object?>.delayed(const Duration(milliseconds: 150), () => 7),
      );
      final chunk = lua.load('return wait() + 1');
      expect(await chunk.callAsync(), [8]);
      final loop = lua.load('wait() while true do end');
      await expectLater(loop.callAsync(), timedOut);
    });
  });

  test('sandbox, memory limit and interruption', () {
    expect(lua.run('return io, os, debug, dofile, loadfile'), [
      null,
      null,
      null,
      null,
      null,
    ]);
    final full = LuaRuntime.create(libraries: LuaLibrary.all);
    try {
      expect(full.eval('return type(os.time())'), 'number');
    } finally {
      full.close();
    }

    lua.memoryLimit = lua.memoryUsed + 256 * 1024;
    expect(
      () => lua.run(
        "local t = {} for i = 1, 1e7 do t[i] = ('x'):rep(100) .. i end",
      ),
      throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.status,
          'status',
          LuaStatus.memory,
        ),
      ),
    );
    lua.memoryLimit = 0;

    lua['stop'] = lua.function((_) {
      lua.interrupt();
      return null;
    });
    expect(
      () => lua.run('stop() while true do pcall(function() end) end'),
      throwsA(
        isA<LuaBridgeException>().having(
          (e) => e.status,
          'status',
          LuaStatus.interrupted,
        ),
      ),
    );
    expect(lua.eval('return 2'), 2);
  });

  group('an interruption cannot be swallowed', () {
    late LuaFunction stop;
    setUp(() {
      stop = lua.function((_) {
        lua.interrupt();
        return null;
      });
      lua['stop'] = stop;
    });

    Matcher interrupted() => throwsA(
      isA<LuaBridgeException>().having(
        (e) => e.status,
        'status',
        LuaStatus.interrupted,
      ),
    );

    test('by returning a caught interruption at once', () {
      expect(
        () => lua.run('stop() return pcall(function() while true do end end)'),
        interrupted(),
      );
      expect(
        () => lua.run(
          'stop() local ok = coroutine.resume(coroutine.create('
          'function() while true do end end)) return ok',
        ),
        interrupted(),
      );
      final function = lua.eval(
        'return function() stop() return pcall(function() while true do end end) end',
      ) as LuaFunction;
      expect(() => function.call(), interrupted());
      function.release();
      expect(lua.eval('return 1'), 1);
    });

    test('by a coroutine that catches it and yields', () {
      final body = lua.eval(
        'return function() stop() '
        'coroutine.yield(pcall(function() while true do end end)) end',
      ) as LuaFunction;
      final thread = body.coroutine();
      expect(() => thread.resume(), interrupted());
      body.release();
      thread.release();
      final returning = lua.eval(
        'return function() stop() '
        'return pcall(function() while true do end end) end',
      ) as LuaFunction;
      final other = returning.coroutine();
      expect(() => other.resume(), interrupted());
      returning.release();
      other.release();
      expect(lua.eval('return 2'), 2);
    });

    test('but stops nothing when no Lua code runs', () {
      lua.interrupt();
      expect(lua.eval('return 1'), 1);
      lua.interrupt();
      expect(
        lua.eval('local n = 0 for i = 1, 100000 do n = n + i end return n'),
        5000050000,
      );
      final table = lua.table({'a': 1});
      lua.interrupt();
      expect(table['a'], 1);
      table.release();
    });
  });

  test('closing invalidates the runtime and its handles', () {
    final other = LuaRuntime.create();
    final table = other.table({'a': 1});
    final released = other.table();
    released.release();
    expect(() => released['a'], throwsStateError);
    other.close();
    other.close();
    expect(other.isClosed, isTrue);
    expect(() => other.run('return 1'), throwsStateError);
    expect(() => table['a'], throwsStateError);
    expect(() => lua['foreign'] = table, throwsArgumentError);
  });
}
