/// Downloads a Lua source archive into a local tree for the `lua_source`
/// setting of `flutter_lua_bridge`.
///
/// The build hook of `flutter_lua_bridge` compiles a bundled release or a
/// local tree and never downloads. Run this once, commit or cache the tree,
/// and point the hook at it:
///
/// ```sh
/// dart run flutter_lua_bridge_lua_fetch \
///   --url https://www.lua.org/ftp/lua-5.4.9.tar.gz \
///   --sha256 <digest> --out third_party/lua-5.4.9
/// ```
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

/// Downloads [url], verifies it against [sha256] when given, and unpacks
/// the Lua source tree it contains into [output].
///
/// The archive may be a zip, a tar or a gzip-compressed tar. Its Lua tree
/// is the shallowest directory with `src/lua.h`; [output] receives that
/// directory's contents, so `output/src/lua.h` exists afterwards. An
/// existing [output] is replaced only with [force].
///
/// Returns the SHA-256 of the downloaded archive, to pin in later runs.
Future<String> fetchLuaSource({
  required Uri url,
  required Directory output,
  String? sha256,
  bool force = false,
}) async {
  final expected = _validateSha256(sha256);
  if (output.existsSync() && !force) {
    throw FileSystemException(
      'The output directory exists; pass force to replace it',
      output.path,
    );
  }

  final bytes = await _download(url);
  final actual = sha256Hex(bytes);
  if (expected != null && actual != expected) {
    throw FormatException(
      'Lua archive SHA-256 mismatch for $url; '
      'expected $expected, found $actual.',
    );
  }

  output.parent.createSync(recursive: true);
  final staging = output.parent.createTempSync('.lua-fetch-');
  try {
    extractLuaArchive(bytes, url.path, staging);
    final root =
        findLuaSourceRoot(staging) ??
        (throw FormatException(
          'The archive has no Lua source tree (a directory with src/lua.h): '
          '$url',
        ));
    if (output.existsSync()) output.deleteSync(recursive: true);
    root.renameSync(output.path);
  } finally {
    if (staging.existsSync()) staging.deleteSync(recursive: true);
  }
  return actual;
}

/// The lowercase hexadecimal SHA-256 of [bytes].
String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// Unpacks [bytes] into [destination], rejecting symlinks and paths that
/// leave it. [name] (a file name or URL path) helps choose the format; the
/// content is checked as well.
void extractLuaArchive(List<int> bytes, String name, Directory destination) {
  final lower = name.toLowerCase();
  final archive = switch (true) {
    _ when lower.endsWith('.zip') || _looksLikeZip(bytes) =>
      ZipDecoder().decodeBytes(bytes),
    _
        when lower.endsWith('.tar.gz') ||
            lower.endsWith('.tgz') ||
            _looksLikeGzip(bytes) =>
      TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes)),
    _ => TarDecoder().decodeBytes(bytes),
  };

  for (final file in archive.files) {
    if (file.isSymbolicLink) {
      throw FormatException(
        'Lua archive contains an unsupported symlink: ${file.name}',
      );
    }
    final path = file.name.replaceAll('\\', '/');
    final segments = path.split('/');
    if (path.startsWith('/') ||
        segments.contains('..') ||
        segments.first.contains(':')) {
      throw FormatException(
        'Lua archive contains an unsafe path: ${file.name}',
      );
    }
    if (path.isEmpty || path == '.' || path.endsWith('/') || !file.isFile) {
      if (path.isNotEmpty && path != '.') {
        Directory.fromUri(destination.uri.resolve(path))
            .createSync(recursive: true);
      }
      continue;
    }
    final target = File.fromUri(destination.uri.resolve(path));
    target.parent.createSync(recursive: true);
    target.writeAsBytesSync(file.content);
  }
}

/// The shallowest directory under [root], [root] included, that holds
/// `src/lua.h`.
Directory? findLuaSourceRoot(Directory root) {
  var level = [root];
  while (level.isNotEmpty) {
    for (final candidate in level) {
      if (File.fromUri(candidate.uri.resolve('src/lua.h')).existsSync()) {
        return candidate;
      }
    }
    level = [
      for (final directory in level)
        ...directory.listSync(followLinks: false).whereType<Directory>(),
    ];
  }
  return null;
}

Future<List<int>> _download(Uri url) async {
  if (url.scheme != 'http' && url.scheme != 'https') {
    throw FormatException('Only http(s) URLs can be fetched: $url');
  }
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Could not download the Lua source (HTTP ${response.statusCode})',
        uri: url,
      );
    }
    final bytes = BytesBuilder(copy: false);
    await response.forEach(bytes.add);
    return bytes.takeBytes();
  } finally {
    client.close(force: true);
  }
}

String? _validateSha256(String? value) {
  final digest = value?.trim().toLowerCase();
  if (digest == null || digest.isEmpty) return null;
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
    throw const FormatException('sha256 must be a 64-character hex digest.');
  }
  return digest;
}

bool _looksLikeZip(List<int> bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 &&
    bytes[1] == 0x4b &&
    bytes[2] == 0x03 &&
    bytes[3] == 0x04;

bool _looksLikeGzip(List<int> bytes) =>
    bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
