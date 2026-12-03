# flutter_lua_bridge

Run Lua in Flutter and Dart apps, and call it in both directions. Lua is
compiled from source for the target platform by a build hook; nothing needs
to be installed.

```sh
flutter pub add flutter_lua_bridge
```

Android, iOS, macOS, Linux and Windows; the web is not supported. Needs
Flutter 3.47 (Dart 3.13) or later: with an older Flutter, pub quietly
resolves an old 0.1.x release that this page does not describe.

There are two ways to use it. Start with the first; the second is there
for what a contract cannot describe.

## The usual way: a typed contract

You describe the API once, as a Dart abstract class, and
[`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen)
generates both sides from it. What that gives you:

- **The two sides cannot drift apart.** Rename a method or change a type,
  and the build fails: a compile error in Dart, a type error in Teal. Not a
  crash after release.
- **Values are checked at the boundary.** A Lua function that returns the
  wrong type throws a `LuaTypeException` that names the value
  (`BattleApi.damage.result`), what was expected and what came back,
  instead of passing a wrong value on into the app.
- **Dart sees a plain Dart interface.** The generated client `implements`
  your class: completion, types, and a fake in tests. Data classes and
  enums are converted for you.
- **Lua is typed too.** The generator writes Teal declarations, so the
  editor completes the Lua side and the build checks it. A method the
  script forgot is reported by name when it loads.
- **Lua can be tested without the app**:
  `dart run flutter_lua_bridge_codegen:run`.

The price is a `build_runner` step, and a contract holds only `bool`,
`int`, `double`, `String`, enums, data classes, lists and string-keyed maps
of these. For anything else, see the second way below.

```dart
// Without a contract: names are strings, types are casts.
final damage = (lua.module('battle') as LuaTable).call('damage', [12, 5]).first as int;

// With a contract: a Dart method, checked when you build.
final damage = battle.damage(12, 5);
```

The contract, in `lib/bridge/battle.dart`:

```dart
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'battle.g.dart';

@LuaApi(module: 'battle')           // implemented in Lua, called from Dart
abstract class BattleApi {
  int damage(int attack, int defense);
}
```

The implementation, in `lua/src/battle.tl` (Teal, or plain Lua):

```lua
local bridge = require("battle_bridge")
return bridge.bindBattleApi({
  damage = function(attack: integer, defense: integer): integer
    return math.max(0, attack - defense)
  end,
})
```

The call:

```dart
final lua = LuaRuntime.create();
try {
  final battle = BattleApiClient.load(
    runtime: lua,
    source: await rootBundle.loadString('assets/lua/battle.lua'),
  );
  print(battle.damage(12, 5)); // 7
} finally {
  lua.close();
}
```

That is all the Dart you write against this package:

| Call | Does |
| --- | --- |
| `LuaRuntime.create()` | Opens a sandboxed Lua state |
| `registerHostApi(impl, runtime: lua)` | Gives Lua your Dart implementation of a `@DartApi` interface (generated; only if you have one) |
| `BattleApiClient.load(runtime: lua, source: ...)` | Loads the script and returns the typed client (generated) |
| `lua.close()` | Frees the state, for example in `dispose` |

A failed call throws a `LuaBridgeException`, whose `status` says what went
wrong. The whole workflow, step by step, is
[Getting started](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/getting-started.md).

## Without the generator

`LuaRuntime` also runs Lua directly, for a snippet, a configuration file,
or values a contract cannot describe:

```dart
final lua = LuaRuntime.create(); // LuaLibrary.safe: no io, os or debug
try {
  lua['greet'] = lua.function((args) => 'hello ${args.first}');
  print(lua.eval('return greet("lua")')); // hello lua

  final config = lua.eval('return { size = 3, tags = { "a", "b" } }') as LuaTable;
  print(config.toDart()); // {size: 3, tags: [a, b]}
} on LuaBridgeException catch (e) {
  print('${e.message}\n${e.traceback}');
} finally {
  lua.close();
}
```

Day to day that is `run` / `eval`, `lua['name']` for globals,
`lua.function` for a Dart function Lua calls, and `toDart()` to copy a
table. Modules, Dart objects in Lua, coroutines and limits are in the
[Runtime API](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/runtime-api.md).

## When to read further

| You need | Read |
| --- | --- |
| A slow or untrusted script must not freeze the UI | [A background isolate](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/runtime-api.md#a-background-isolate) (`LuaWorker`) |
| Lua waits for a Dart `Future` | [Asynchronous Dart functions](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/runtime-api.md#asynchronous-dart-functions), or `Future` methods in a [contract](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/codegen-guide.md#asynchronous-methods) |
| Lua delivered from a server | [Loading Lua at runtime](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/dynamic-lua.md), and [Store compliance](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/store-compliance.md) first: it is a technical exploration |
| Another Lua release | [Lua version](#lua-version) below |
| A build or install that fails | [Troubleshooting](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/troubleshooting.md) |

## Lua version

Lua 5.3, 5.4 (default) and 5.5 are bundled. Pick one in the workspace root
`pubspec.yaml`:

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      lua_version: "5.5"
```

A local source tree works too; the build hook never downloads, and
`flutter_lua_bridge_lua_fetch` turns a Lua archive into such a tree. See
[Choosing the Lua source](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/lua-source.md).
