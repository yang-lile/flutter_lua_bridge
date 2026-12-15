import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

import 'package:flutter_lua_bridge/src/hook/lua_source.dart';

Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    final packageName = input.packageName;
    if (input.config.buildCodeAssets) {
      String? readStringDefine(String key) {
        final value = input.userDefines[key];
        // YAML reads an unquoted `lua_version: 5.4` as a number.
        if (value is num) return value.toString();
        if (value != null && value is! String) {
          throw FormatException('$key must be a string.');
        }
        return value as String?;
      }

      if (input.userDefines[removedLuaSha256UserDefine] != null) {
        throw const FormatException(
          '$removedLuaSha256UserDefine belonged to URL sources, which the '
          'hook no longer downloads. Fetch the archive with '
          '`dart run $luaFetchPackage --url <url> --sha256 <digest> '
          '--out <directory>` and set lua_source to that directory.',
        );
      }
      final luaSource = resolveLuaSource(
        packageRoot: input.packageRoot,
        configuredRoot: input.userDefines.path(luaSourceUserDefine),
        configuredSource: readStringDefine(luaSourceUserDefine),
        version: readStringDefine(luaVersionUserDefine),
      );
      final sources = [
        ...luaSource.sourceFiles.map((file) => file.toFilePath()),
        "native/flb.c",
      ];

      // assetName 必须与 FFI 代码中的 @DefaultAsset 注解匹配
      // FFI 注解: @DefaultAsset('package:flutter_lua_bridge/flutter_lua_bridge.dart')
      final builder = CBuilder.library(
        name: packageName,
        assetName: '$packageName.dart',
        sources: sources,
        includes: [luaSource.sourceDirectory.toFilePath(), 'native'],
        libraries: switch (input.config.code.targetOS) {
          // The interruption signal and the deadline watcher need threads,
          // which bionic keeps in libc.
          OS.linux => ['m', 'dl', 'pthread'],
          OS.android => ['m', 'dl'],
          OS.macOS || OS.iOS => ['m'],
          _ => [],
        },
        defines: switch (input.config.code.targetOS) {
          OS.windows => {'LUA_BUILD_AS_DLL': null},
          OS.macOS => {'LUA_USE_MACOSX': null},
          OS.iOS => {'LUA_USE_IOS': null},
          OS.linux || OS.android => {'LUA_USE_LINUX': null},
          _ => {},
        },
      );
      await builder.run(input: input, output: output);
      // Track the configured tree itself so additions/removals invalidate the
      // hook, in addition to the individual files reported by CBuilder.
      output.dependencies.add(luaSource.sourceDirectory);
    }
  });
}
