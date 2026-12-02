// The builders as build_runner runs them, in memory with package:build_test:
// which inputs they take, where they write, and how they fail. What the
// generated code does is covered by failures_test.dart and runtime_test.dart,
// and that the committed fixtures are current by
// tool/generate_example.sh --check.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:flutter_lua_bridge_codegen/builder.dart';
import 'package:test/test.dart';

const _contract = '''
import 'package:flutter_lua_bridge_codegen_annotation/flutter_lua_bridge_codegen_annotation.dart';

@LuaApi(module: 'shop')
abstract class ShopApi {
  int price(String item);
}
''';

/// The sources of every package this test can import, so that contracts
/// resolve their annotations.
Future<TestReaderWriter> _packages(String rootPackage) async {
  final readerWriter = TestReaderWriter(rootPackage: rootPackage);
  await readerWriter.testing.loadIsolateSources();
  return readerWriter;
}

void main() {
  group('bridge', () {
    test('writes the part of a contract library', () async {
      final result = await testBuilder(
        bridgeBuilder(BuilderOptions.empty),
        {'a|lib/bridge/shop.dart': _contract},
        readerWriter: await _packages('a'),
        outputs: {
          'a|lib/bridge/shop.flutter_lua_bridge.g.part': decodedMatches(
            allOf(contains('class ShopApiClient'), contains('module: "shop"')),
          ),
        },
      );
      expect(result.succeeded, isTrue);
    });

    test('writes nothing for a library without a contract', () async {
      final result = await testBuilder(
        bridgeBuilder(BuilderOptions.empty),
        {'a|lib/plain.dart': 'class Plain {}'},
        readerWriter: await _packages('a'),
        outputs: {},
      );
      expect(result.succeeded, isTrue);
    });

    test('fails the build on an invalid contract', () async {
      final result = await testBuilder(
        bridgeBuilder(BuilderOptions.empty),
        {
          'a|lib/bridge/shop.dart': _contract.replaceFirst(
            'int price(String item);',
            'dynamic price(String item);',
          ),
        },
        readerWriter: await _packages('a'),
        outputs: {},
        onLog: (_) {},
      );
      expect(result.succeeded, isFalse);
      expect(result.errors.join('\n'), contains('price'));
    });
  });

  group('teal_types', () {
    test('maps a contract below lib/bridge to lua/types', () async {
      final result = await testBuilder(
        tealTypesBuilder(BuilderOptions.empty),
        {
          'a|lib/bridge/game/shop.dart': _contract,
          // Not below the contracts directory: not an input.
          'a|lib/shop.dart': _contract,
          // Generated parts and libraries without a contract write nothing.
          'a|lib/bridge/shop.g.dart': 'part of "shop.dart";',
          'a|lib/bridge/plain.dart': 'class Plain {}',
        },
        readerWriter: await _packages('a'),
        outputs: {
          'a|lua/types/game/shop_bridge.d.tl': decodedMatches(
            allOf(contains('price'), contains('string')),
          ),
        },
      );
      expect(result.succeeded, isTrue);
    });

    test('follows the contracts and types options', () async {
      final result = await testBuilder(
        tealTypesBuilder(
          const BuilderOptions({'contracts': 'lib/api', 'types': 'tl/gen'}),
        ),
        {'a|lib/api/shop.dart': _contract, 'a|lib/bridge/shop.dart': _contract},
        readerWriter: await _packages('a'),
        outputs: {'a|tl/gen/shop_bridge.d.tl': anything},
      );
      expect(result.succeeded, isTrue);
    });
  });

  group('teal', () {
    // Compiling Teal needs the worker process: see teal_builder_test.dart.
    test('copies Lua sources and skips declarations', () async {
      const lua = 'return { answer = 42 }\n';
      final result = await testBuilder(
        tealBuilder(BuilderOptions.empty),
        {
          'a|lua/src/plain.lua': lua,
          'a|lua/src/ui/theme.lua': lua,
          'a|lua/src/host.d.tl': 'local record host end return host',
          // Not below the sources directory: not an input.
          'a|lua/other/plain.lua': lua,
        },
        outputs: {
          'a|assets/lua/plain.lua': lua,
          'a|assets/lua/ui/theme.lua': lua,
        },
      );
      expect(result.succeeded, isTrue);
    });

    test('follows the sources and output options', () async {
      const lua = 'return 1\n';
      final result = await testBuilder(
        tealBuilder(
          const BuilderOptions({'sources': 'scripts', 'output': 'build/lua'}),
        ),
        {'a|scripts/main.lua': lua, 'a|lua/src/main.lua': lua},
        outputs: {'a|build/lua/main.lua': lua},
      );
      expect(result.succeeded, isTrue);
    });
  });
}
