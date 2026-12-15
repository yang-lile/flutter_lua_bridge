// Lua tables read as data, the way a JSON document would be: what
// `LuaTable.toDart` gives for every shape of table, what it refuses, and how
// the values it refuses (functions, coroutines, userdata) are still reached
// through handles.
import 'dart:typed_data';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:test/test.dart';

void main() {
  late LuaRuntime lua;
  setUp(() => lua = LuaRuntime.create());
  tearDown(() => lua.close());

  LuaTable table(String code) => lua.eval('return $code')! as LuaTable;

  group('toDart copies', () {
    final copies = <String, (String, Object?)>{
      'scalars': (
        '{ i = 1, f = 1.5, s = "中文", yes = true, no = false }',
        {'i': 1, 'f': 1.5, 's': '中文', 'yes': true, 'no': false},
      ),
      'a sequence as a List': ('{ "a", "b", "c" }', ['a', 'b', 'c']),
      'an empty table as an empty Map': ('{}', <Object, Object?>{}),
      'nested tables': (
        '{ list = { { id = 1 }, { id = 2 } }, map = { inner = { 1, 2 } } }',
        {
          'list': [
            {'id': 1},
            {'id': 2},
          ],
          'map': {
            'inner': [1, 2],
          },
        },
      ),
      'a sequence with other keys as a Map': (
        '{ 1, 2, x = 3 }',
        {1: 1, 2: 2, 'x': 3},
      ),
      'a sequence with a hole as a Map': ('{ 1, nil, 3 }', {1: 1, 3: 3}),
      'integer keys that do not start at 1 as a Map': (
        '{ [0] = "a", [1] = "b" }',
        {0: 'a', 1: 'b'},
      ),
      'string keys that look like numbers as strings': (
        '{ ["1"] = "a", ["2"] = "b" }',
        {'1': 'a', '2': 'b'},
      ),
      'the full int64 range': (
        '{ math.maxinteger, math.mininteger }',
        [9223372036854775807, -9223372036854775808],
      ),
      'floats as doubles, also whole ones': (
        '{ 1.0, 2^53, 3 }',
        [1.0, 9007199254740992.0, 3],
      ),
      'infinities': ('{ 1/0, -1/0 }', [double.infinity, -double.infinity]),
      'a table shared by two fields, twice': (
        '(function() local s = { 1 } return { a = s, b = s } end)()',
        {
          'a': [1],
          'b': [1],
        },
      ),
      'strings with NUL and multi-byte characters': (
        '{ "a\\0b", "\\u{1F600}" }',
        ['a\x00b', '😀'],
      ),
    };
    for (final MapEntry(key: name, value: (code, expected)) in copies.entries) {
      test(name, () => expect(table(code).toDart(), expected));
    }

    test('NaN', () {
      expect((table('{ 0/0 }').toDart() as List).single, isNaN);
    });

    test('the raw fields, without running metamethods', () {
      expect(
        table(
          'setmetatable({ a = 1 }, {'
          '  __index = function(_, k) return k end,'
          '  __pairs = function() error("not called") end,'
          '})',
        ).toDart(),
        {'a': 1},
      );
    });

    test('64 levels of nesting and 100000 keys and values, not more', () {
      String nested(int levels) =>
          '(function() local root = {} local t = root '
          'for i = 1, $levels do t.n = {} t = t.n end return root end)()';
      expect(table(nested(63)).toDart(), isA<Map<Object?, Object?>>());
      expect(
        table(nested(64)).toDart,
        throwsA(_failure(contains('nested too deeply'))),
      );
      String sequence(int length) =>
          '(function() local t = {} '
          'for i = 1, $length do t[i] = i end return t end)()';
      // Every entry counts twice: its key and its value.
      expect(table(sequence(40000)).toDart(), hasLength(40000));
      expect(
        table(sequence(60000)).toDart,
        throwsA(_failure(contains('too large to copy'))),
      );
    });
  });

  group('toDart refuses', () {
    final refused = <String, (String, String)>{
      'a function': ('{ f = function() end }', 'a function cannot be copied'),
      'a function of the standard library': (
        '{ print }',
        'a function cannot be copied',
      ),
      'a coroutine': (
        '{ c = coroutine.create(function() end) }',
        'a thread cannot be copied',
      ),
      'a value nested deep inside': (
        '{ a = { b = { { c = function() end } } } }',
        'a function cannot be copied',
      ),
      'a cycle': (
        '(function() local t = {} t.self = t return t end)()',
        'cyclic',
      ),
      'a cycle through several tables': (
        '(function() local a, b = {}, {} a.b = b b.a = a return a end)()',
        'cyclic',
      ),
      'a float key': ('{ [1.5] = "x" }', 'keys of a table copied by value'),
      'a boolean key': ('{ [true] = "x" }', 'keys of a table copied by value'),
      'a table key': ('{ [{}] = "x" }', 'keys of a table copied by value'),
    };
    for (final MapEntry(key: name, value: (code, message)) in refused.entries) {
      test(name, () {
        final handle = table(code);
        expect(handle.toDart, throwsA(_failure(contains(message))));
        // Nothing is left behind: the table and the runtime work as before.
        expect(handle.entries, isNotEmpty);
        expect(lua.eval('return 1 + 1'), 2);
      });
    }

    test('a userdata', () {
      lua['object'] = lua.wrap(DateTime(2020), lua.createClass('Date'));
      expect(
        table('{ when = object }').toDart,
        throwsA(_failure(contains('cannot be copied'))),
      );
    });
  });

  group('handles reach what toDart refuses', () {
    test('functions, coroutines and userdata in a table', () {
      final date = DateTime(2020);
      lua['object'] = lua.wrap(date, lua.createClass('Date'));
      final mixed = table(
        '{ name = "mixed", add = function(a, b) return a + b end,'
        '  task = coroutine.create(function(x) return x * 2 end),'
        '  when = object, list = { 1, 2 } }',
      );
      expect(mixed['name'], 'mixed');
      expect((mixed['add']! as LuaFunction).call([2, 3]), [5]);
      expect((mixed['task']! as LuaThread).resume([21]), [42]);
      expect((mixed['when']! as LuaUserdata).object, same(date));
      // A nested table is a handle; its own data can still be copied.
      expect((mixed['list']! as LuaTable).toDart(), [1, 2]);
      expect(
        mixed.entries.map((key, value) => MapEntry(key, value.runtimeType)),
        {
          'name': String,
          'add': LuaFunction,
          'task': LuaThread,
          'when': LuaUserdata,
          'list': LuaTable,
        },
      );
    });

    test('any value as a key', () {
      final keyed = table('{ [1.5] = "float", [true] = "boolean" }');
      expect(keyed[1.5], 'float');
      expect(keyed[true], 'boolean');
      expect(keyed.entries, {1.5: 'float', true: 'boolean'});
    });

    test('strings that are not UTF-8, as bytes', () {
      // Text arrives as a String, anything else as the bytes.
      final handle = table('{ "é", string.char(0, 255), ok = "ascii" }');
      expect(handle[1], 'é');
      expect(handle[2], isA<Uint8List>());
      expect(handle[2], [0, 255]);
      expect(handle.toDart(), {
        1: 'é',
        2: [0, 255],
        'ok': 'ascii',
      });
      expect(handle.sequence[1], [0, 255]);
      // luaBytes gives the bytes whichever way the string arrived.
      expect(luaBytes(handle[1]), [0xC3, 0xA9]);
      expect(luaBytes(handle[2]), [0, 255]);
      expect(() => luaBytes(1), throwsArgumentError);
      // Bytes survive a round trip, and Lua can work on them.
      final blob = Uint8List.fromList(List.generate(256, (i) => i));
      lua['blob'] = blob;
      expect(luaBytes(lua.eval('return blob')), blob);
      expect(lua.eval('return #blob'), 256);
      final packed = lua.eval('return string.pack("<i4d", 7, 0.5)');
      final data = ByteData.sublistView(luaBytes(packed));
      expect(data.getInt32(0, Endian.little), 7);
      expect(data.getFloat64(4, Endian.little), 0.5);
      // A Dart function receives them the same way.
      lua['length'] = lua.function((args) => luaBytes(args.single).length);
      expect(lua.eval('return length(string.char(255, 254))'), 2);
    });
  });

  group('Dart data becomes a table', () {
    test('nested lists and maps, with handles and bytes inside', () {
      final add = lua.eval('return function(a, b) return a + b end');
      lua['data'] = {
        'list': [
          1,
          [2, 3],
          {'deep': true},
        ],
        'add': add,
        'bytes': Uint8List.fromList([0, 255]),
        1: 'integer key',
        2.5: 'float key',
        true: 'boolean key',
      };
      expect(
        lua.run(
          'return data.list[2][2], data.list[3].deep, data.add(1, 2), '
          '#data.bytes, data[1], data[2.5], data[true]',
        ),
        [3, true, 3, 2, 'integer key', 'float key', 'boolean key'],
      );
    });

    test('a null value is an absent field', () {
      lua['data'] = {'a': null, 'b': 1};
      expect(lua.run('return data.a, data.b'), [null, 1]);
      expect((lua['data']! as LuaTable).toDart(), {'b': 1});
    });

    test('what Lua cannot hold is refused', () {
      expect(
        () => lua['data'] = {'when': DateTime(2020)},
        throwsA(isA<LuaTypeException>()),
      );
      final cyclic = <String, Object?>{};
      cyclic['self'] = cyclic;
      expect(
        () => lua['data'] = cyclic,
        throwsA(_failure(contains('nesting limit'))),
      );
      expect(
        () => lua['data'] = {double.nan: 1},
        throwsA(_failure(contains('NaN'))),
      );
      expect(lua.eval('return data'), isNull);
    });
  });
}

Matcher _failure(Matcher message) =>
    isA<LuaBridgeException>().having((e) => e.message, 'message', message);
