## Unreleased

- Breaking: `LuaOptimization` and `LuaApi.optimization` are removed with the
  safety levels of `flutter_lua_bridge_codegen`. Write
  `@LuaApi(module: ...)`; every generated client returns the declared type
  and throws `LuaBridgeException`.

## 0.2.0

- Require Dart 3.14, together with `flutter_lua_bridge` and
  `flutter_lua_bridge_codegen` 0.2.0. The annotations are unchanged.

## 0.1.0

- Initial release: `@LuaApi`, `@DartApi`, `@LuaName` and `LuaOptimization`
  for `flutter_lua_bridge` contracts.
