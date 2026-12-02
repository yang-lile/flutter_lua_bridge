import 'dart:io';

import 'package:test/test.dart';

import 'package:flutter_lua_bridge/src/hook/lua_source.dart';

void main() {
  test('uses the bundled Lua source tree by default', () {
    final source = resolveLuaSource(packageRoot: _packageRoot());

    expect(source.sourceFiles.length, luaLibrarySources.length);
    expect(source.sourceDirectory.path, contains('third_party/lua-5.4.'));
  });

  test('bundles the three supported Lua release lines', () {
    final versions = bundledLuaVersions(_packageRoot());
    expect(versions.map((v) => v.substring(0, 3)), ['5.3', '5.4', '5.5']);
  });

  for (final line in ['5.3', '5.4', '5.5']) {
    test('selects the bundled Lua $line release by lua_version', () {
      final source = resolveLuaSource(
        packageRoot: _packageRoot(),
        version: line,
      );
      expect(source.sourceDirectory.path, contains('third_party/lua-$line.'));
      expect(source.sourceFiles.length, luaLibrarySources.length);
    });
  }

  test('rejects a lua_version that is not bundled', () {
    expect(
      () => bundledLuaSource(packageRoot: _packageRoot(), version: '5.1'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Bundled releases: 5.3.6, 5.4.9, 5.5.0'),
        ),
      ),
    );
  });

  test('rejects a missing Lua source tree', () {
    final directory = Directory.systemTemp.createTempSync('flb-lua-missing-');
    addTearDown(() => directory.deleteSync(recursive: true));

    expect(
      () => LuaSource.fromRoot(directory.uri),
      throwsA(isA<FormatException>()),
    );
  });

  test('accepts a custom Lua source tree without version validation', () {
    final directory = _createSourceTree(version: 505);
    addTearDown(() => directory.deleteSync(recursive: true));

    final source = resolveLuaSource(
      packageRoot: _packageRoot(),
      configuredRoot: directory.uri,
      configuredSource: directory.path,
    );
    expect(source.sourceFiles.length, luaLibrarySources.length);
  });

  test('rejects a URL source and names the fetch package', () {
    expect(
      () => resolveLuaSource(
        packageRoot: _packageRoot(),
        configuredSource: 'https://www.lua.org/ftp/lua-5.4.9.tar.gz',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(luaFetchPackage),
        ),
      ),
    );
  });
}

Uri _packageRoot() {
  final current = Directory.current.absolute;
  if (Directory.fromUri(current.uri.resolve('third_party/')).existsSync()) {
    return current.uri;
  }
  return Directory.fromUri(current.uri.resolve('packages/flutter_lua_bridge/'))
      .absolute
      .uri;
}

Directory _createSourceTree({required int version}) {
  final root = Directory.systemTemp.createTempSync('flb-lua-custom-');
  final source = Directory.fromUri(root.uri.resolve('src/'))..createSync();
  File.fromUri(source.uri.resolve('lua.h'))
      .writeAsStringSync('#define LUA_VERSION_NUM $version\n');
  for (final name in luaLibrarySources) {
    File.fromUri(source.uri.resolve(name)).createSync();
  }
  return root;
}
