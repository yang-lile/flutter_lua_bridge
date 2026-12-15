# flutter_lua_bridge_codegen_annotation

The annotations that mark a Dart abstract class as an API shared between
Dart and Lua. The package has no dependencies.
`package:flutter_lua_bridge/flutter_lua_bridge.dart` exports these
annotations, so an app imports only that library and does not depend on
this package directly.

| Annotation | Meaning |
| --- | --- |
| `@LuaApi(module: 'battle')` | The interface is implemented in Lua or Teal and called from Dart. |
| `@DartApi(module: 'host')` | The interface is implemented in Dart and called from Lua. |
| `@LuaName('calculate_damage')` | The name of a method, field or enum value on the Lua side. |

[`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen)
reads the annotations and generates the code. See [Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html) and the
[rules for annotated classes](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html#contract-rules)
(both also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/), 中文).
