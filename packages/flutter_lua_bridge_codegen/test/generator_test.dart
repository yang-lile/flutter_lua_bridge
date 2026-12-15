import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:flutter_lua_bridge_codegen/flutter_lua_bridge_codegen.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

const _import =
    "import 'dart:async';\n"
    "import 'dart:typed_data';\n"
    "import 'package:flutter_lua_bridge_codegen_annotation/flutter_lua_bridge_codegen_annotation.dart';";

/// One contract to resolve. Every case is declared while `main` runs, and
/// all of them are resolved together in `setUpAll`: one analysis context for
/// the whole file instead of one per case.
class Case {
  Case(this.libraries);

  /// Library name to content; the contract is the library `contract`.
  final Map<String, String> libraries;
  Object? _outcome;

  Future<BridgeSchema?> schema() {
    final outcome = _outcome;
    return outcome is InvalidGenerationSource
        ? Future.error(outcome)
        : Future.value(outcome as BridgeSchema?);
  }
}

final _cases = <Case>[];

Case read(Map<String, String> sources) {
  final contract = Case(sources);
  _cases.add(contract);
  return contract;
}

Case parse(
  String methods, {
  String data = '',
  String annotation = "@LuaApi(module: 'test')",
}) => read({
  'contract': '$data\n$annotation\nabstract class TestApi { $methods }',
});

Future<void> _resolveAll() => resolveSources(
  {
    for (final (index, contract) in _cases.indexed)
      for (final entry in contract.libraries.entries)
        'a|lib/c$index/${entry.key}.dart': '$_import\n${entry.value}',
  },
  (resolver) async {
    for (final (index, contract) in _cases.indexed) {
      final library = await resolver.libraryFor(
        AssetId('a', 'lib/c$index/contract.dart'),
      );
      try {
        contract._outcome = readBridgeSchema(library, name: 'contract');
      } on InvalidGenerationSource catch (error) {
        contract._outcome = error;
      }
    }
  },
  readAllSourcesFromFilesystem: true,
);

final Matcher rejects = throwsA(isA<InvalidGenerationSource>());

void main() {
  setUpAll(_resolveAll);

  final add = parse('int add(int value);');
  test('emits all three artifacts from one schema', () async {
    final schema = (await add.schema())!;
    expect(schema.bridgeModule, 'contract_bridge');
    expect(emitDart(schema), contains('class TestApiClient'));
    expect(emitLua(schema), contains('bindTestApi'));
    expect(emitTeal(schema), contains('record TestApi'));
  });

  final plain = read({'contract': 'class Plain { final int a = 1; }'});
  test('ignores libraries without an API', () async {
    expect(await plain.schema(), isNull);
  });

  test('the client implements the interface and throws', () async {
    final schema = (await add.schema())!;
    final dart = emitDart(schema);
    expect(dart, contains('class TestApiClient implements TestApi'));
    expect(dart, contains('int add(int value)'));
    expect(
      dart,
      contains('// ignore_for_file: invalid_use_of_internal_member'),
    );
    // The Lua glue only checks that the implementation is complete: errors
    // and types are handled by the runtime and by the Dart codecs.
    final lua = emitLua(schema);
    expect(lua, contains('"TestApi.add is missing"'));
    expect(lua, isNot(contains('pcall')));
    expect(lua, isNot(contains('status =')));
  });

  final renamedDart = parse('@LuaName("add") int plus(int value);');
  final later = parse('Future<int> add(int value);');
  final wider = parse('int add(int value, int bonus);');
  final other = parse(
    'int add(int value);',
    annotation: "@LuaApi(module: 'other')",
  );
  test('the fingerprint follows what a Lua script sees', () async {
    final schema = (await add.schema())!;
    final fingerprint = schema.fingerprint;
    expect(fingerprint, matches(RegExp(r'^[0-9a-f]{16}$')));
    expect(schema.fingerprintConstant, 'contractContractFingerprint');
    expect(
      emitDart(schema),
      contains('const contractContractFingerprint = "$fingerprint";'),
    );
    expect(emitTeal(schema), contains('-- Contract fingerprint: $fingerprint'));
    // It is a value for the application to compare. The runtime does not
    // check it, so the Lua glue does not carry it.
    expect(emitLua(schema), isNot(contains(fingerprint)));

    // Dart-only changes keep it.
    expect((await renamedDart.schema())!.fingerprint, fingerprint);
    expect((await later.schema())!.fingerprint, fingerprint);
    // Changes a script can see do not.
    expect((await wider.schema())!.fingerprint, isNot(fingerprint));
    expect((await other.schema())!.fingerprint, isNot(fingerprint));
  });

  test('the fingerprint constant is named after the contract', () {
    String constant(String name) => BridgeSchema(
      name: name,
      apis: const [],
      data: const [],
      enums: const [],
    ).fingerprintConstant;
    expect(constant('battle'), 'battleContractFingerprint');
    expect(constant('basic_api'), 'basicApiContractFingerprint');
    expect(constant('game.battle'), 'gameBattleContractFingerprint');
  });

  final crossLibrary = read({
    'models': '''
enum Mode { @LuaName('easy_mode') easy, hard }
class Unused { final dynamic ignored; Unused(this.ignored); }
class Result {
  const Result(this.mode, {required this.scores});
  final Mode mode;
  @LuaName('points')
  final List<int> scores;
}
''',
    'contract': '''
import 'models.dart';
@LuaApi(module: 'game')
abstract class GameApi {
  @LuaName('run_game')
  Result run(int seed, {required String mode});
}
''',
  });
  test('data classes and enums may come from other libraries', () async {
    final schema = (await crossLibrary.schema())!;
    expect(schema.apis.single.methods.single.luaName, 'run_game');
    expect(schema.apis.single.methods.single.parameters.last.named, isTrue);
    final result = schema.data.single;
    expect(result.name, 'Result');
    expect(result.fields.map((f) => (f.name, f.luaName, f.named)), [
      ('mode', 'mode', false),
      ('scores', 'points', true),
    ]);
    expect(schema.enums.single.values, {'easy': 'easy_mode', 'hard': 'hard'});
    final dart = emitDart(schema);
    // The application's own classes are used; none is re-declared.
    expect(dart, isNot(contains('class Result')));
    expect(dart, isNot(contains('enum Mode')));
    expect(dart, contains('return Result('));
    expect(dart, contains('scores: bridgeList(bridgeInt).decode('));
    expect(
      emitTeal(schema),
      contains('run_game: function(integer, string): Result'),
    );
  });

  final implied = parse(
    'Score get_(Grade grade);',
    data: '''
enum Grade { low, high; static const best = high; }
class Score {
  const Score(this.value);
  final int value;
  int get doubled => value * 2;
}
''',
  );
  test('getters and static members are not taken for fields', () async {
    final schema = (await implied.schema())!;
    expect(schema.data.single.fields.map((f) => f.name), ['value']);
    expect(schema.enums.single.values.keys, ['low', 'high']);
  });

  final asynchronous = parse(
    'Future<int> later(int value); Future<void> wait(); int now();',
  );
  test('a Future result marks an asynchronous method', () async {
    final schema = (await asynchronous.schema())!;
    final methods = {for (final m in schema.apis.single.methods) m.name: m};
    expect(methods['later']!.isAsync, isTrue);
    expect(methods['later']!.result.name, 'int');
    expect(methods['wait']!.result.name, 'void');
    expect(methods['now']!.isAsync, isFalse);
    final dart = emitDart(schema);
    expect(dart, contains('Future<int> later(int value) async'));
    expect(dart, contains('_binding.callAsync("later"'));
    // Lua sees plain functions.
    expect(emitTeal(schema), contains('later: function(integer): integer'));
    expect(emitTeal(schema), contains('wait: function(): ()'));
  });

  final named = parse('int add(int value, {required int bonus});');
  test('supports required named parameters', () async {
    final schema = (await named.schema())!;
    expect(emitDart(schema), contains('required int bonus'));
    expect(emitTeal(schema), contains('function(integer, integer): integer'));
  });

  final bytes = parse(
    'Uint8List pack(Uint8List value, {required List<Uint8List> parts});'
    'Uint8List? find(Map<String, Uint8List> files);',
  );
  test('reads Uint8List as the bytes of a Lua string', () async {
    final schema = (await bytes.schema())!;
    final dart = emitDart(schema);
    expect(dart, contains('bridgeBytes'));
    expect(dart, contains('bridgeList(bridgeBytes)'));
    expect(dart, contains('bridgeNullable(bridgeBytes)'));
    expect(dart, contains('Uint8List pack(Uint8List value'));
    expect(
      emitTeal(schema),
      allOf(
        contains('pack: function(string, {string}): string'),
        contains('find: function({string: string}): string'),
      ),
    );
  });

  final renamed = parse('@LuaName("finish") int end();');
  final keyword = parse('int end();');
  test('allows explicit renaming of Lua keywords in Dart members', () async {
    expect(emitLua((await renamed.schema())!), contains('"finish"'));
    expect(keyword.schema(), rejects);
  });

  final inherited = read({
    'contract': '''
abstract interface class Base { int add(int value); }
abstract interface class Shared implements Base {
  @LuaName('sub_one') int subOne(int value);
}
@LuaApi(module: 'fast')
abstract class FastApi implements Shared {}
@LuaApi(module: 'safe')
abstract class SafeApi implements Shared { void reset(); }
@DartApi(module: 'host')
abstract class HostApi implements Base {}
''',
  });
  test('APIs may inherit methods from plain abstract interfaces', () async {
    final schema = (await inherited.schema())!;
    expect(
      {
        for (final api in schema.apis)
          api.name: [for (final m in api.methods) m.luaName],
      },
      {
        'FastApi': ['sub_one', 'add'],
        'SafeApi': ['reset', 'sub_one', 'add'],
        'HostApi': ['add'],
      },
    );
    final dart = emitDart(schema);
    expect(dart, contains('class FastApiClient implements FastApi'));
    expect(dart, contains('int subOne(int value)'));
    expect(emitTeal(schema), contains('sub_one: function(integer): integer'));
    expect(emitLua(schema), contains('"SafeApi.add is missing"'));
  });

  final invalidInterfaces = {
    'extends': '''
abstract class Base { int add(int value); }
@LuaApi(module: "a") abstract class A extends Base {}
''',
    'mixin': '''
mixin Base { int add(int value); }
@LuaApi(module: "a") abstract class A with Base {}
''',
    'generic interface': '''
abstract interface class Base<T> { T get_(); }
@LuaApi(module: "a") abstract class A implements Base<int> {}
''',
    'concrete interface method': '''
abstract interface class Base { int add(int value) => value; }
@LuaApi(module: "a") abstract class A implements Base {}
''',
    'interface field': '''
abstract interface class Base { int get size; int add(int value); }
@LuaApi(module: "a") abstract class A implements Base {}
''',
    'another API': '''
@LuaApi(module: "a") abstract class A { int add(int value); }
@LuaApi(module: "b") abstract class B implements A {}
''',
  }.map((name, source) => MapEntry(name, read({'contract': source})));
  test('rejects unsupported API inheritance', () {
    for (final entry in invalidInterfaces.entries) {
      expect(entry.value.schema(), rejects, reason: entry.key);
    }
  });

  final unsupported = {
    'Future parameter': 'int get_(Future<int> value);',
    'nullable Future': 'Future<int>? get_();',
    'nested Future': 'Future<Future<int>> get_();',
    'FutureOr': 'FutureOr<int> get_();',
    'Stream': 'Stream<int> get_();',
    'dynamic': 'dynamic get_();',
    'typed data other than bytes': 'Float64List get_();',
    'a list of integers as bytes': 'void get_(Int8List value);',
    'Object': 'Object get_();',
    'nullable array elements': 'List<int?> get_();',
    'nullable map values': 'Map<String, int?> get_();',
    'integer map keys': 'Map<int, String> get_();',
    'untyped collections': 'List get_();',
    'function parameter': 'void get_(void Function() callback);',
    'optional parameter': 'int get_([int value = 1]);',
    'optional named parameter': 'int get_({int value = 1});',
    'generic method': 'T get_<T>(T value);',
    'getter': 'int get value;',
    'concrete method': 'int getValue() => 1;',
    'void parameter': 'int get_(void value);',
    'Object member name': 'int hashCode();',
    'no methods': '',
  };
  for (final entry in unsupported.entries) {
    final contract = parse(entry.value);
    test('rejects ${entry.key}', () {
      expect(contract.schema(), rejects);
    });
  }

  final dataCases = {
    'recursive': 'class Data { final Data? child; Data(this.child); }',
    'inheritance': 'class Base {} class Data extends Base { final int value; Data(this.value); }',
    'mutable field': 'class Data { int value; Data(this.value); }',
    'field outside the constructor': 'class Data { final int value; final int extra = 1; Data(this.value); }',
    'optional constructor parameter':
        'class Data { final int value; Data([this.value = 1]); }',
    'no unnamed constructor':
        'class Data { final int value; Data.named(this.value); }',
    'duplicate Lua field': 'class Data { @LuaName("v") final int a; @LuaName("v") final int b; Data(this.a, this.b); }',
    'Object member field':
        'class Data { final int toString; Data(this.toString); }',
    'enhanced enum': 'enum Data { a; int get code => 1; }',
    'enum with a setter': 'enum Data { a; set code(int value) {} }',
    'enum with a field': 'enum Data { a; final int code = 1; }',
  }.map((name, data) => MapEntry(name, parse('Data get_();', data: data)));
  test('rejects unsupported data classes', () {
    for (final entry in dataCases.entries) {
      expect(entry.value.schema(), rejects, reason: entry.key);
    }
  });

  final invalidApis = {
    'duplicate module': '''
@LuaApi(module: "a") abstract class A { int get_(); }
@DartApi(module: "a") abstract class B { int get_(); }
''',
    'both directions': '@LuaApi(module: "a") @DartApi(module: "b") abstract class A { int get_(); }',
    'concrete class': '@LuaApi(module: "a") class A { int get_() => 1; }',
    'module name': '@LuaApi(module: "a b") abstract class A { int get_(); }',
    'API passed as data': '''
@LuaApi(module: "a") abstract class A { int get_(); }
@LuaApi(module: "b") abstract class B { A get_(); }
''',
  }.map((name, source) => MapEntry(name, read({'contract': source})));
  test('rejects invalid API declarations', () {
    for (final entry in invalidApis.entries) {
      expect(entry.value.schema(), rejects, reason: entry.key);
    }
  });
}
