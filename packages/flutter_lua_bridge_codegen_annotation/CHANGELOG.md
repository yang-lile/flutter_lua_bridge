## 0.3.2

- Documentation only: the README is worded more plainly. The annotations
  are the same.

## 0.3.1

- Documentation only. The README links to the
  [documentation site](https://yang-lile.github.io/flutter_lua_bridge/), in English and Chinese.

## 0.3.0

- Breaking: `LuaOptimization` and `LuaApi.optimization` are removed with the
  safety levels of `flutter_lua_bridge_codegen`. Write
  `@LuaApi(module: ...)`; every generated client returns the declared type
  and throws `LuaBridgeException`.
- `pubspec.yaml` declares the platforms of `flutter_lua_bridge` (Android,
  iOS, macOS, Linux, Windows), so that pub.dev lists the same ones for
  every package. The web is not supported.
- Requires Dart 3.13 (Flutter 3.47) instead of Dart 3.14 (Flutter 3.50).
  The newest stable Flutter is still the one the package is developed on.

## 0.2.0

- Require Dart 3.14, together with `flutter_lua_bridge` and
  `flutter_lua_bridge_codegen` 0.2.0. The annotations are unchanged.

## 0.1.0

- Initial release: `@LuaApi`, `@DartApi`, `@LuaName` and `LuaOptimization`
  for `flutter_lua_bridge` contracts.
