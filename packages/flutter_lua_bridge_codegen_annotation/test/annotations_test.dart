import 'package:flutter_lua_bridge_codegen_annotation/flutter_lua_bridge_codegen_annotation.dart';
import 'package:test/test.dart';

void main() {
  test('LuaApi leaves the optimization to the builder by default', () {
    expect(const LuaApi(module: 'game').optimization, isNull);
    expect(
      const LuaApi(
        module: 'game',
        optimization: LuaOptimization.o3,
      ).optimization,
      LuaOptimization.o3,
    );
  });
}
