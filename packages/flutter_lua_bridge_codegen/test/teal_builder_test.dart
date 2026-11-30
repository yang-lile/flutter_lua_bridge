// The Teal builder compiling through the worker process, in memory with
// package:build_test. Run with `dart test -P teal-worker`; see dart_test.yaml.
@Tags(['teal-worker'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:flutter_lua_bridge_codegen/builder.dart';
import 'package:flutter_lua_bridge_codegen/src/builders/teal_worker_client.dart';
import 'package:test/test.dart';

const _package = 'flutter_lua_bridge_codegen';
const _options = BuilderOptions({
  'contracts': 'test/fixtures',
  'types': 'test/fixtures/lua/types',
  'sources': 'test/fixtures/lua/src',
  'output': 'test/fixtures/lua/out',
});

String _fixture(String path) => File('test/fixtures/$path').readAsStringSync();

void main() {
  tearDownAll(TealWorkerClient.stopAll);

  final declaration = {
    '$_package|test/fixtures/lua/types/battle_bridge.d.tl': _fixture(
      'lua/types/battle_bridge.d.tl',
    ),
  };

  test('compiles Teal against the declarations, as committed', () async {
    final result = await testBuilder(
      tealBuilder(_options),
      {
        '$_package|test/fixtures/lua/src/battle.tl': _fixture(
          'lua/src/battle.tl',
        ),
        '$_package|test/fixtures/lua/src/plain.lua': _fixture(
          'lua/src/plain.lua',
        ),
        ...declaration,
      },
      outputs: {
        '$_package|test/fixtures/lua/out/battle.lua': _fixture(
          'lua/out/battle.lua',
        ),
        '$_package|test/fixtures/lua/out/plain.lua': _fixture(
          'lua/out/plain.lua',
        ),
      },
    );
    expect(result.succeeded, isTrue);
  });

  test('a Teal error fails the build and writes no Lua', () async {
    final logs = <String>[];
    final result = await testBuilder(
      tealBuilder(_options),
      {
        '$_package|test/fixtures/lua/src/broken.tl':
            'local count: number = "three"\nreturn count\n',
        ...declaration,
      },
      outputs: {},
      onLog: (log) => logs.add('${log.level.name}: ${log.message}'),
    );
    expect(result.succeeded, isFalse);
    expect(
      logs.where((log) => log.startsWith('SEVERE')).join('\n'),
      allOf(contains('Teal errors'), contains('broken.tl')),
    );
  });
}
