// Runs Lua from Dart with LuaRuntime directly. The recommended way is a typed
// contract, from which flutter_lua_bridge_codegen generates both sides; see
// the example of that package. Use LuaRuntime directly for what a contract
// cannot describe.
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

void main() {
  final lua = LuaRuntime.create(); // LuaLibrary.safe by default
  try {
    lua['greet'] = lua.function((args) => 'hello ${args.first}');
    print(lua.eval('return greet("lua")')); // hello lua

    final config =
        lua.eval('return { size = 3, tags = { "a", "b" } }') as LuaTable;
    print(config.toDart()); // {size: 3, tags: [a, b]}

    try {
      lua.eval('error("boom")');
    } on LuaBridgeException catch (e) {
      print(e.message); // (chunk):1: boom
    }
  } finally {
    lua.close();
  }
}
