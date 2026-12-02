import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_lua_bridge_lua_fetch/flutter_lua_bridge_lua_fetch.dart';
import 'package:test/test.dart';

void main() {
  late Directory temp;
  late HttpServer server;
  late List<int> served;
  var requests = 0;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('flb-lua-fetch-');
    requests = 0;
    served = _zip({
      'lua-custom/README': 'Lua',
      'lua-custom/src/lua.h': '#define LUA_VERSION_NUM 505\n',
      'lua-custom/src/lapi.c': '',
    });
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests++;
      request.response
        ..statusCode = request.uri.path == '/missing.zip'
            ? HttpStatus.notFound
            : HttpStatus.ok
        ..add(served);
      request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    temp.deleteSync(recursive: true);
  });

  Uri url([String path = '/lua.zip']) =>
      Uri.parse('http://127.0.0.1:${server.port}$path');

  test('unpacks the Lua tree of a pinned archive into the output', () async {
    final output = Directory('${temp.path}/lua');
    final digest = await fetchLuaSource(
      url: url(),
      output: output,
      sha256: sha256Hex(served).toUpperCase(),
    );

    expect(digest, sha256Hex(served));
    expect(File('${output.path}/src/lua.h').existsSync(), isTrue);
    expect(File('${output.path}/README').existsSync(), isTrue);
    expect(
      temp.listSync().map((e) => e.uri.pathSegments.last),
      isNot(contains(startsWith('.lua-fetch-'))),
    );
  });

  test('unpacks a gzip-compressed tar', () async {
    served = GZipEncoder().encodeBytes(
      TarEncoder().encodeBytes(_archive({'lua-5/src/lua.h': ''})),
    );
    final output = Directory('${temp.path}/lua');
    await fetchLuaSource(url: url('/lua.tar.gz'), output: output);
    expect(File('${output.path}/src/lua.h').existsSync(), isTrue);
  });

  test('rejects an archive with the wrong SHA-256', () async {
    final output = Directory('${temp.path}/lua');
    await expectLater(
      fetchLuaSource(url: url(), output: output, sha256: '0' * 64),
      throwsA(isA<FormatException>()),
    );
    expect(output.existsSync(), isFalse);
  });

  test('rejects an archive without src/lua.h', () async {
    served = _zip({'other/readme.txt': 'no Lua here'});
    final output = Directory('${temp.path}/lua');
    await expectLater(
      fetchLuaSource(url: url(), output: output),
      throwsA(isA<FormatException>()),
    );
    expect(output.existsSync(), isFalse);
  });

  test('rejects an archive path that leaves the output', () {
    final bytes = _zip({'../escape/src/lua.h': ''});
    expect(
      () => extractLuaArchive(bytes, 'lua.zip', temp),
      throwsA(isA<FormatException>()),
    );
    expect(Directory('${temp.parent.path}/escape').existsSync(), isFalse);
  });

  test('keeps an existing output unless forced', () async {
    final output = Directory('${temp.path}/lua')..createSync();
    await expectLater(
      fetchLuaSource(url: url(), output: output),
      throwsA(isA<FileSystemException>()),
    );
    expect(requests, 0);

    await fetchLuaSource(url: url(), output: output, force: true);
    expect(File('${output.path}/src/lua.h').existsSync(), isTrue);
  });

  test('reports an HTTP error', () async {
    await expectLater(
      fetchLuaSource(
        url: url('/missing.zip'),
        output: Directory('${temp.path}/lua'),
      ),
      throwsA(isA<HttpException>()),
    );
  });
}

Archive _archive(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, text) {
    final bytes = utf8.encode(text);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return archive;
}

List<int> _zip(Map<String, String> files) =>
    ZipEncoder().encodeBytes(_archive(files));
