# flutter_lua_bridge_codegen_annotation

Small, dependency free annotations for describing a Dart/Lua bridge contract.
`package:flutter_lua_bridge/flutter_lua_bridge.dart` re-exports them, so a
contract library needs only that one import.

| Annotation | Meaning |
| --- | --- |
| `@LuaApi(module: 'battle')` | The interface is implemented in Lua or Teal and called from Dart. |
| `@DartApi(module: 'host')` | The interface is implemented in Dart and called from Lua. |
| `@LuaName('calculate_damage')` | The name of a method, field or enum value on the Lua side. |

Everything else is done by
[`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen);
see [Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html) and the
[code generator reference](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html#contract-rules)
(both also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/), 中文).
