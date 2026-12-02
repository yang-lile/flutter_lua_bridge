import 'package:flutter_lua_bridge_codegen_annotation/flutter_lua_bridge_codegen_annotation.dart';
import 'package:test/test.dart';

void main() {
  test('the annotations keep what they are given', () {
    expect(const LuaApi(module: 'game').module, 'game');
    expect(const DartApi(module: 'host').module, 'host');
    expect(const LuaName('MAX_HP').name, 'MAX_HP');
  });
}
