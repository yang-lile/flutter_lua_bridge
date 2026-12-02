// Downloads a Lua source archive into a local tree:
//
//   dart run flutter_lua_bridge_lua_fetch --url <url> --out <directory>
//     [--sha256 <digest>] [--force]
import 'dart:io';

import 'package:flutter_lua_bridge_lua_fetch/flutter_lua_bridge_lua_fetch.dart';

const _usage = '''
Download a Lua source archive, verify it and unpack it into a local tree
for the lua_source setting of flutter_lua_bridge.

Usage: dart run flutter_lua_bridge_lua_fetch --url <url> --out <directory>
           [--sha256 <digest>] [--force]

  --url      http(s) URL of a zip, tar or tar.gz Lua source archive
  --out      directory to create; it receives src/lua.h and the sources
  --sha256   expected SHA-256 of the archive (recommended)
  --force    replace --out if it exists''';

Future<void> main(List<String> args) async {
  String? url, out, digest;
  var force = false;
  for (var i = 0; i < args.length; i++) {
    String value() =>
        i + 1 < args.length ? args[++i] : _fail('${args[i]} needs a value');
    switch (args[i]) {
      case '--url':
        url = value();
      case '--out':
        out = value();
      case '--sha256':
        digest = value();
      case '--force':
        force = true;
      case '-h' || '--help':
        stdout.writeln(_usage);
        return;
      default:
        _fail('Unknown argument: ${args[i]}');
    }
  }
  if (url == null || out == null) _fail('--url and --out are required');

  try {
    final actual = await fetchLuaSource(
      url: Uri.parse(url),
      output: Directory(out),
      sha256: digest,
      force: force,
    );
    stdout.writeln('''
Unpacked $url into $out (sha256 $actual).
${digest == null ? 'Pass --sha256 $actual next time to pin the archive.\n' : ''}
Point the flutter_lua_bridge build hook at it in the workspace root pubspec.yaml:

hooks:
  user_defines:
    flutter_lua_bridge:
      lua_source: $out''');
  } on Exception catch (error) {
    stderr.writeln(error);
    exit(1);
  }
}

Never _fail(String message) {
  stderr
    ..writeln(message)
    ..writeln()
    ..writeln(_usage);
  exit(64);
}
