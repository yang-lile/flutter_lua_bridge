// Strings between Dart and Lua, by encoding. A Lua string is a sequence of
// bytes with no encoding of its own; a Dart String is UTF-16. The bridge
// carries text as UTF-8 and everything else as bytes: these tests pin down
// what happens to well formed UTF-8, to ill formed UTF-8, and to text in the
// other encodings a script meets (UTF-16, UTF-32, Latin-1, GBK, Big5,
// Shift_JIS, EUC-KR).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:test/test.dart';

Uint8List bytesOf(List<int> values) => Uint8List.fromList(values);

/// A Lua expression for the string that holds exactly [bytes].
String luaLiteral(List<int> bytes) =>
    '"${bytes.map((byte) => '\\${byte.toString().padLeft(3, '0')}').join()}"';

void main() {
  late LuaRuntime lua;
  late LuaFunction echo;
  setUp(() {
    lua = LuaRuntime.create();
    echo = lua.eval('return function(value) return value end')! as LuaFunction;
  });
  tearDown(() => lua.close());

  Object? fromLua(List<int> bytes) => lua.eval('return ${luaLiteral(bytes)}');

  group('UTF-8 text is a String on both sides', () {
    final texts = {
      'ASCII': 'plain text 123',
      'empty': '',
      'two bytes (Latin, Greek, Cyrillic)': 'é ñ ü ß Ω Привет',
      'three bytes (CJK, kana, hangul)': '中文字符 にほんご 한국어',
      'four bytes (emoji, rare CJK)': '🙂 𠮷 𝄞',
      'an emoji sequence of several code points': '👨‍👩‍👧‍👦 🇨🇳 👍🏽',
      'combining marks, not normalised': 'é é',
      'right to left': 'مرحبا שלום',
      'NUL and control characters': 'a\u0000b\tc\r\nd\u007f',
      'a byte order mark': '﻿text',
      'noncharacters and the last code point': '￾￿\u{10FFFF}',
      'the replacement character itself': 'a�b',
      'the first code point of each length': '\u0080ࠀ\u{10000}',
      'the last code point of each length': '\u007f߿￿',
      'around the surrogate range': '퟿',
    };
    for (final MapEntry(key: name, value: text) in texts.entries) {
      test(name, () {
        final encoded = utf8.encode(text);
        // Dart to Lua and back, as an argument and as a global.
        expect(echo.call([text]).single, text);
        lua['text'] = text;
        expect(lua['text'], text);
        // Lua holds exactly the UTF-8 bytes.
        expect(lua.eval('return #text'), encoded.length);
        expect(
          (lua.eval('return { string.byte(text, 1, -1) }')! as LuaTable)
              .toDart(),
          encoded.isEmpty ? isEmpty : encoded,
        );
        // Lua to Dart from the bytes, and from Lua's own utf8 library.
        expect(fromLua(encoded), text);
        expect(lua.eval('return utf8.len(text)'), text.runes.length);
        if (text.isNotEmpty) {
          expect(
            lua.eval('return utf8.char(utf8.codepoint(text, 1, -1))'),
            text,
          );
        }
        // The bytes are the same whichever way the string is read.
        expect(luaBytes(lua['text']), encoded);
      });
    }

    test('in keys, nested data, source code, names and messages', () {
      const text = '键 🙂';
      lua['data'] = {
        text: [
          text,
          {text: text},
        ],
      };
      expect((lua['data']! as LuaTable).toDart(), {
        text: [
          text,
          {text: text},
        ],
      });
      expect(lua.eval('return data["$text"][1]'), text);
      // Source code is UTF-8: literals and comments.
      expect(lua.eval('-- 注释 🙂\nreturn "$text" .. "!"'), '$text!');
      // Global names and module names.
      lua['名字'] = 1;
      expect(lua.eval('return _G["名字"]'), 1);
      lua.loadModule('模块', source: 'return { value = "$text" }');
      expect(lua.eval('return require("模块").value'), text);
      // Error messages and chunk names.
      expect(
        () => lua.run('error("出错了 🙂")', name: '=脚本.lua'),
        throwsA(
          isA<LuaBridgeException>()
              .having((e) => e.message, 'message', '脚本.lua:1: 出错了 🙂')
              .having((e) => e.source, 'source', '脚本.lua')
              .having((e) => e.line, 'line', 1),
        ),
      );
      // A Dart function receives and returns text.
      lua['shout'] = lua.function((args) => '${args.single}！');
      expect(lua.eval('return shout("$text")'), '$text！');
    });

    test('source code that starts with a byte order mark', () {
      // Editors on Windows write one; it is not part of the program.
      expect(lua.eval('\uFEFFreturn "中文"'), '中文');
      lua.loadModule('marked', source: '\uFEFFreturn { value = 1 }');
      expect(lua.eval('return require("marked").value'), 1);
      expect(
        lua
            .load(bytesOf([0xEF, 0xBB, 0xBF, ...utf8.encode('return 2')]))
            .call(),
        [2],
      );
      // Inside a string it is a character like any other.
      expect(lua.eval('return "\uFEFF"'), '\uFEFF');
    });

    test('a long string, and every code point of the BMP', () {
      final long = '中🙂a' * 100000;
      expect(echo.call([long]).single, long);
      final all = String.fromCharCodes([
        for (var code = 0; code < 0x10000; code++)
          if (code < 0xD800 || code > 0xDFFF) code,
      ]);
      expect(echo.call([all]).single, all);
    });
  });

  group('a Dart String that is not Unicode text', () {
    // UTF-16 allows a surrogate without its pair; UTF-8 has no form for
    // it. Dart's own encoder writes U+FFFD, and so does the bridge.
    test('an unpaired surrogate becomes U+FFFD', () {
      for (final text in ['a\uD83Db', '\uDE42', 'x\uDE42\uD83D']) {
        final result = echo.call([text]).single! as String;
        expect(result, utf8.decode(utf8.encode(text)), reason: text);
        expect(result, contains('�'));
        expect(result.length, text.length);
      }
    });
  });

  group('bytes that are not UTF-8 arrive as a Uint8List', () {
    final illFormed = {
      'a byte that is never used': [0x61, 0xFF, 0x62],
      'a continuation byte alone': [0x80],
      'a sequence cut short': [0xE4, 0xB8],
      'a sequence cut short at the end of text': [0x61, 0xF0, 0x9F, 0x99],
      'an overlong NUL (modified UTF-8)': [0xC0, 0x80],
      'an overlong slash': [0xE0, 0x80, 0xAF],
      'a surrogate (CESU-8, WTF-8)': [0xED, 0xA0, 0xBD, 0xED, 0xB9, 0x82],
      'beyond U+10FFFF': [0xF4, 0x90, 0x80, 0x80],
      'a five byte form': [0xF8, 0x88, 0x80, 0x80, 0x80],
      'text with one bad byte in the middle': [
        ...utf8.encode('中文'),
        0xFE,
        ...utf8.encode('字符'),
      ],
    };
    for (final MapEntry(key: name, value: bytes) in illFormed.entries) {
      test(name, () {
        final value = fromLua(bytes);
        expect(value, isA<Uint8List>());
        expect(value, bytes);
        expect(luaBytes(value), bytes);
        // And back: Lua has the same bytes again.
        lua['back'] = value;
        expect(lua.eval('return back == ${luaLiteral(bytes)}'), isTrue);
      });
    }

    test('every single byte from 0x80', () {
      for (var byte = 0x80; byte < 0x100; byte++) {
        expect(lua.eval('return string.char($byte)'), [byte]);
      }
    });

    test('what Lua builds outside Unicode', () {
      // utf8.char accepts a surrogate and, before Lua 5.4, nothing larger
      // than U+10FFFF; both are bytes for Dart.
      expect(lua.eval('return utf8.char(0xD800)'), [0xED, 0xA0, 0x80]);
      expect(lua.eval('return ("中文"):sub(1, 4)'), [...utf8.encode('中'), 0xE6]);
      // Cutting text between characters keeps it text.
      expect(lua.eval('return ("中文"):sub(1, 3)'), '中');
    });

    test('in tables, as values and as keys', () {
      final table =
          lua.eval('return { "é", "\\255", bad = "\\255\\254" }')! as LuaTable;
      expect(table.toDart(), {
        1: 'é',
        2: [0xFF],
        'bad': [0xFF, 0xFE],
      });
      // A key that is not text is a key of bytes, found by iterating: a
      // Uint8List is equal only to itself.
      final keyed = lua.eval('return { ["\\255"] = 1 }')! as LuaTable;
      expect((keyed.toDart() as Map).keys.single, [0xFF]);
      expect(keyed.entries.keys.single, [0xFF]);
    });

    test('in a message, a printed line and a chunk name, shown as U+FFFD', () {
      expect(
        () => lua.run('error("bad \\255 byte", 0)'),
        throwsA(
          isA<LuaBridgeException>().having(
            (e) => e.message,
            'message',
            'bad � byte',
          ),
        ),
      );
      final lines = <String>[];
      lua.onPrint = lines.add;
      lua.run('print("a\\255b", "中")');
      expect(lines, ['a�b\t中']);
    });

    test('where text is required, it is refused by type', () {
      expect(
        () => bridgeString.decode(fromLua([0xFF]), 'result'),
        throwsA(isA<LuaTypeException>()),
      );
      expect(bridgeBytes.decode(fromLua([0xFF]), 'result'), [0xFF]);
      expect(bridgeBytes.decode(fromLua([0x61]), 'result'), [0x61]);
    });
  });

  group('text in another encoding is bytes', () {
    // The same word, 中文, and others, as other encodings write them.
    final encodings = {
      'UTF-16LE with a byte order mark': [0xFF, 0xFE, 0x2D, 0x4E, 0x87, 0x65],
      'UTF-16BE with a byte order mark': [0xFE, 0xFF, 0x4E, 0x2D, 0x65, 0x87],
      'UTF-16LE of an emoji': [0x3D, 0xD8, 0x42, 0xDE],
      'UTF-32LE': [0x2D, 0x4E, 0x00, 0x00, 0x87, 0x65, 0x00, 0x00],
      'GBK / GB18030': [0xD6, 0xD0, 0xCE, 0xC4],
      'GB18030, four bytes': [0x81, 0x30, 0x81, 0x30],
      'Big5': [0xA4, 0xA4, 0xA4, 0xE5],
      'Shift_JIS': [0x93, 0xFA, 0x96, 0x7B, 0x8C, 0xEA],
      'EUC-JP': [0xC6, 0xFC, 0xCB, 0xDC, 0xB8, 0xEC],
      'EUC-KR': [0xC7, 0xD1, 0xB1, 0xB9, 0xBE, 0xEE],
      'Latin-1 / Windows-1252': [0x63, 0x61, 0x66, 0xE9],
      'Windows-1251': [0xCF, 0xF0, 0xE8, 0xE2, 0xE5, 0xF2],
    };
    for (final MapEntry(key: name, value: bytes) in encodings.entries) {
      test(name, () {
        final value = fromLua(bytes);
        expect(value, isA<Uint8List>(), reason: 'not a String by accident');
        expect(value, bytes);
        // Dart to Lua as bytes, and Lua sees each one.
        lua['encoded'] = bytesOf(bytes);
        expect(lua.eval('return #encoded'), bytes.length);
        expect(lua.eval('return encoded:byte(-1)'), bytes.last);
        expect(luaBytes(echo.call([bytesOf(bytes)]).single), bytes);
      });
    }

    test('decoded in Dart with the codec of the encoding', () {
      expect(
        latin1.decode(luaBytes(fromLua([0x63, 0x61, 0x66, 0xE9]))),
        'café',
      );
      final utf16 = luaBytes(
        fromLua([0x2D, 0x4E, 0x87, 0x65, 0x3D, 0xD8, 0x42, 0xDE]),
      );
      expect(String.fromCharCodes(utf16.buffer.asUint16List()), '中文🙂');
      // And encoded in Dart for a script that expects the encoding.
      lua['latin'] = latin1.encode('café');
      expect(lua.eval('return #latin, latin:byte(4)'), 4);
      expect(lua.eval('return latin:byte(4)'), 0xE9);
    });

    // The reason for luaBytes: whether bytes are also UTF-8 depends on
    // their content, not on what the script meant.
    test('bytes that are valid UTF-8 by chance arrive as a String', () {
      // Latin-1 "Ã©" is the UTF-8 of "é".
      final mojibake = fromLua([0xC3, 0xA9]);
      expect(mojibake, 'é');
      expect(latin1.decode(luaBytes(mojibake)), 'Ã©');
      // ASCII is the same in every one of these encodings but UTF-16/32.
      expect(fromLua(ascii.encode('plain')), 'plain');
      // UTF-16 of ASCII text is valid UTF-8 with NULs in it.
      final wide = fromLua([0x41, 0x00, 0x42, 0x00]);
      expect(wide, 'A\u0000B\u0000');
      expect(luaBytes(wide), [0x41, 0x00, 0x42, 0x00]);
      // Packed numbers too.
      expect(lua.eval('return string.pack("<I4", 0x41424344)'), 'DCBA');
      expect(luaBytes(lua.eval('return string.pack("<I4", 0xFFFFFFFF)')), [
        0xFF,
        0xFF,
        0xFF,
        0xFF,
      ]);
    });
  });

  group('in a LuaWorker', () {
    test('text and bytes cross the isolate as they cross the bridge', () async {
      final worker = await LuaWorker.spawn(
        setup: (lua) => lua.run(
          'function echo(value) return value end\n'
          'function gbk() return "\\214\\208\\206\\196" end',
        ),
      );
      addTearDown(worker.close);
      expect(await worker.call('echo', ['中文 🙂']), ['中文 🙂']);
      expect(await worker.call('gbk', []), [
        [0xD6, 0xD0, 0xCE, 0xC4],
      ]);
      expect(
        await worker.call('echo', [
          bytesOf([0xFF, 0x00, 0x80]),
        ]),
        [
          [0xFF, 0x00, 0x80],
        ],
      );
    });
  });
}
