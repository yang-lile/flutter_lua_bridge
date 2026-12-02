import 'dart:io';

/// User-define keys read from the consuming application's pubspec.
const luaSourceUserDefine = 'lua_source';
const luaVersionUserDefine = 'lua_version';

/// The user-define of the removed URL source; setting it is an error.
const removedLuaSha256UserDefine = 'lua_sha256';

/// The package that downloads a Lua source archive into a local tree.
const luaFetchPackage = 'flutter_lua_bridge_lua_fetch';

/// Directory, relative to the package root, holding the bundled Lua releases
/// as unmodified `lua-<version>/` trees.
const bundledLuaDirectory = 'third_party/';

/// The bundled release line used when the application selects nothing.
const defaultLuaVersion = '5.4';

/// The Lua library sources required by the bridge.
///
/// Keep this list explicit. The Lua source directory also contains the
/// standalone `lua.c` and `luac.c` programs, which must not be compiled into
/// the native asset.
const luaLibrarySources = <String>[
  'lapi.c',
  'lauxlib.c',
  'lbaselib.c',
  'lcode.c',
  'lcorolib.c',
  'lctype.c',
  'ldblib.c',
  'ldebug.c',
  'ldo.c',
  'ldump.c',
  'lfunc.c',
  'lgc.c',
  'linit.c',
  'liolib.c',
  'llex.c',
  'lmathlib.c',
  'lmem.c',
  'loadlib.c',
  'lobject.c',
  'lopcodes.c',
  'loslib.c',
  'lparser.c',
  'lstate.c',
  'lstring.c',
  'lstrlib.c',
  'ltable.c',
  'ltablib.c',
  'ltm.c',
  'lundump.c',
  'lutf8lib.c',
  'lvm.c',
  'lzio.c',
];

/// A validated local Lua source tree.
final class LuaSource {
  LuaSource._({required this.root, required this.sourceDirectory});

  /// The Lua source tree root, containing the `src/` directory.
  final Uri root;

  /// The directory containing Lua headers and C sources.
  final Uri sourceDirectory;

  List<Uri> get sourceFiles => [
    for (final name in luaLibrarySources) sourceDirectory.resolve(name),
  ];

  /// Resolves and validates a Lua source tree without imposing a version.
  factory LuaSource.fromRoot(Uri root) {
    final rootDirectory = Directory.fromUri(root).absolute;
    if (!rootDirectory.existsSync()) {
      throw FormatException(
        'Lua source directory does not exist: ${rootDirectory.path}',
      );
    }

    final sourceDirectory = rootDirectory.uri.resolve('src/');
    final sourceDirectoryFile = Directory.fromUri(sourceDirectory);
    if (!sourceDirectoryFile.existsSync()) {
      throw FormatException(
        'Lua source directory must contain src/: ${rootDirectory.path}',
      );
    }

    final header = File.fromUri(sourceDirectory.resolve('lua.h'));
    if (!header.existsSync()) {
      throw FormatException('Lua source is missing src/lua.h: ${header.path}');
    }

    final missing = <String>[];
    for (final name in luaLibrarySources) {
      if (!File.fromUri(sourceDirectory.resolve(name)).existsSync()) {
        missing.add(name);
      }
    }
    if (missing.isNotEmpty) {
      throw FormatException(
        'Lua source is missing required library files in '
        '${sourceDirectoryFile.path}: ${missing.join(', ')}',
      );
    }

    return LuaSource._(
      root: rootDirectory.uri,
      sourceDirectory: sourceDirectory,
    );
  }
}

/// Resolves the bundled release or a local source tree.
///
/// The hook does not download: an http(s) [configuredSource] is rejected
/// with a pointer to [luaFetchPackage], which fetches an archive into a
/// local tree once, before the build.
LuaSource resolveLuaSource({
  required Uri packageRoot,
  Uri? configuredRoot,
  String? configuredSource,
  String? version,
}) {
  final source = configuredSource?.trim();
  if (source == null || source.isEmpty) {
    if (configuredRoot != null) return LuaSource.fromRoot(configuredRoot);
    return bundledLuaSource(packageRoot: packageRoot, version: version);
  }

  final uri = Uri.tryParse(source);
  final isWindowsDrivePath = RegExp(r'^[A-Za-z]:[\\/]').hasMatch(source);
  if (!isWindowsDrivePath &&
      uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https')) {
    throw FormatException(
      'lua_source no longer accepts a URL: $source. Download the archive '
      'into a local tree with `dart run $luaFetchPackage --url <url> '
      '--out <directory>` and set lua_source to that directory.',
    );
  }
  if (!isWindowsDrivePath && uri != null && uri.scheme == 'file') {
    return LuaSource.fromRoot(uri);
  }
  if (!isWindowsDrivePath && uri != null && uri.scheme.isNotEmpty) {
    throw FormatException(
      'Unsupported Lua source URI scheme: ${uri.scheme}. '
      'Use a local path.',
    );
  }

  return LuaSource.fromRoot(configuredRoot ?? packageRoot.resolve(source));
}

/// The bundled Lua versions, oldest first (for example `5.3.6`, `5.4.9`).
List<String> bundledLuaVersions(Uri packageRoot) {
  final directory = Directory.fromUri(packageRoot.resolve(bundledLuaDirectory));
  if (!directory.existsSync()) return const [];
  final versions = <String>[
    for (final entry in directory.listSync().whereType<Directory>())
      if (_bundledName(entry) case final name? when name.startsWith('lua-'))
        name.substring('lua-'.length),
  ];
  return versions..sort(_compareVersions);
}

/// Selects a bundled Lua release.
///
/// [version] may be a release line (`5.4`) or an exact release (`5.4.9`). A
/// release line selects its newest bundled release. Without a version the
/// [defaultLuaVersion] line is used.
LuaSource bundledLuaSource({required Uri packageRoot, String? version}) {
  final requested = switch (version?.trim()) {
    null || '' => defaultLuaVersion,
    final value => value,
  };
  final available = bundledLuaVersions(packageRoot);
  final matches = [
    for (final candidate in available)
      if (candidate == requested || candidate.startsWith('$requested.'))
        candidate,
  ];
  if (matches.isEmpty) {
    throw FormatException(
      'No bundled Lua release matches lua_version "$requested". '
      'Bundled releases: ${available.join(', ')}. '
      'Set lua_source to use another source tree.',
    );
  }
  return LuaSource.fromRoot(
    packageRoot.resolve('${bundledLuaDirectory}lua-${matches.last}/'),
  );
}

String? _bundledName(Directory directory) {
  final segments = directory.uri.pathSegments.where((s) => s.isNotEmpty);
  return segments.isEmpty ? null : segments.last;
}

int _compareVersions(String left, String right) {
  final a = left.split('.').map(int.tryParse).toList();
  final b = right.split('.').map(int.tryParse).toList();
  for (var i = 0; i < a.length && i < b.length; i++) {
    final difference = (a[i] ?? 0).compareTo(b[i] ?? 0);
    if (difference != 0) return difference;
  }
  return a.length.compareTo(b.length);
}
