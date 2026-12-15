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
`int`, `double`, `String`, `Uint8List`, enums, data classes, lists and
string-keyed maps of these. For anything else, see the second way below.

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
[Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html).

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
[Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html).

## Performance

Measured against the other script engines for Flutter, in a release build
on macOS (Apple silicon), with `flutter_lua_bridge` 0.5.0 and Lua 5.4:

| | `flutter_lua_bridge` | Others measured |
| --- | ---: | ---: |
| Create a runtime and load a script | 35 µs | 88 µs to 9.9 ms |
| One call from Dart into the script | 254 ns | 385 ns to 22 µs |
| One call from the script into Dart | 272 ns | 596 ns to 2.7 µs |
| `fib(25)` inside the script | 3.4 ms | 4.5 ms to 4.7 s |
| Added to a macOS app (two architectures) | 0.78 MB | 0.21 to 19.3 MB |

The engines, the workloads and what the numbers mean are in
[Performance compared with other engines](https://yang-lile.github.io/flutter_lua_bridge/performance.html);
the measurements can be repeated with
[`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks).

## Documentation

| You need | Read |
| --- | --- |
| A slow or untrusted script must not freeze the UI | [A background isolate](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html#a-background-isolate) (`LuaWorker`) |
| Lua waits for a Dart `Future` | [Asynchronous Dart functions](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html#asynchronous-dart-functions), or `Future` methods in a [contract](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html#asynchronous-methods) |
| Lua delivered from a server | [Loading Lua at runtime](https://yang-lile.github.io/flutter_lua_bridge/dynamic-lua.html), and [Store compliance](https://yang-lile.github.io/flutter_lua_bridge/store-compliance.html) first: it is a technical exploration |
| Another Lua release (5.3, 5.4 or 5.5) | [Choosing the Lua source](https://yang-lile.github.io/flutter_lua_bridge/lua-source.html) |
| A build or install that fails | [Troubleshooting](https://yang-lile.github.io/flutter_lua_bridge/troubleshooting.html) |

The whole documentation is at
[yang-lile.github.io/flutter_lua_bridge](https://yang-lile.github.io/flutter_lua_bridge/),
also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/) (中文).
