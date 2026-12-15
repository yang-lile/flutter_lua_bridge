# flutter_lua_bridge

Run Lua in Flutter and Dart apps. Dart can call Lua functions, and Lua can
call Dart functions. A build hook compiles Lua from source for the target
platform, so no Lua toolchain has to be installed.

```sh
flutter pub add flutter_lua_bridge
```

Supported platforms: Android, iOS, macOS, Linux and Windows. The web is
not supported. Flutter 3.47 (Dart 3.13) or later is required: with an older
Flutter, pub selects an old 0.1.x release without a warning, and this page
does not describe that release.

There are two ways to use the package:

1. **A typed interface with generated code** (recommended). You declare
   the API as a Dart abstract class; the types of that class are enforced
   on both sides.
2. **The runtime alone**, for code that a typed interface cannot describe.

## Recommended: a typed interface

You declare the API once, as a Dart abstract class.
[`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen)
generates the Dart side and the Lua side from that class. The
documentation calls this class a *contract*: a type specification that
both languages must satisfy.

- **Dart and Lua stay consistent.** If you rename a method or change a
  type, the build fails with a compile error in Dart and a type error in
  Teal. The mismatch is found at build time, not in a released app.
- **Values are checked when they cross between the languages.** If a Lua
  function returns the wrong type, the call throws a `LuaTypeException`.
  The exception names the value (`BattleApi.damage.result`), the expected
  type and the actual value.
- **Dart code uses an ordinary Dart interface.** The generated client
  `implements` your class, so code completion and static types work, and
  tests can replace it with their own implementation. Data classes and
  enums are converted automatically.
- **The Lua side is typed as well.** The generator writes Teal
  declarations, so the editor completes Lua code and the build type checks
  it. A method that the script does not implement is reported by name
  when the script is loaded.
- **Lua can be tested without starting the app**:
  `dart run flutter_lua_bridge_codegen:run`.

Requirements and limits: the project needs a `build_runner` step, and an
interface can use only these types: `bool`, `int`, `double`, `String`,
`Uint8List`, enums, data classes, and lists and string-keyed maps of them.
For everything else, use the runtime directly, as described below.

```dart
// Without a typed interface: names are strings, and results need casts.
final damage = (lua.module('battle') as LuaTable).call('damage', [12, 5]).first as int;

// With a typed interface: a Dart method, checked at build time.
final damage = battle.damage(12, 5);
```

The interface, in `lib/bridge/battle.dart`:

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

These are the only calls an app makes to this package:

| Call | Does |
| --- | --- |
| `LuaRuntime.create()` | Opens a sandboxed Lua state |
| `registerHostApi(impl, runtime: lua)` | Gives Lua your Dart implementation of a `@DartApi` interface (generated; only if you have one) |
| `BattleApiClient.load(runtime: lua, source: ...)` | Loads the script and returns the typed client (generated) |
| `lua.close()` | Frees the state, for example in `dispose` |

A call that fails throws a `LuaBridgeException`. Its `status` identifies
the kind of failure. The complete workflow is described step by step in
[Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html).

## Without the generator

`LuaRuntime` can also run Lua directly. Use it for a short script, a
configuration file, or values that a typed interface cannot describe:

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

The most common operations are `run` and `eval` to execute Lua,
`lua['name']` to read and write globals, `lua.function` to make a Dart
function callable from Lua, and `toDart()` to copy a table. Modules, Dart
objects in Lua, coroutines and resource limits are described in the
[Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html).

## Performance

Measured against the other script engines for Flutter, in a release build
on macOS (Apple silicon), with `flutter_lua_bridge` 0.5.0 and Lua 5.4:

| | `flutter_lua_bridge` | Others measured |
| --- | ---: | ---: |
| Create a runtime and load a script | 35 µs | 94 µs to 8.9 ms |
| One call from Dart into the script | 293 ns | 388 ns to 22 µs |
| One call from the script into Dart | 302 ns | 540 ns to 2.8 µs |
| `fib(25)` inside the script | 3.4 ms | 5.0 ms to 5.0 s |
| Added to a macOS app (two architectures) | 0.80 MB | 0.20 to 19.3 MB |

The engines, the workloads and what the numbers mean are in
[Performance compared with other engines](https://yang-lile.github.io/flutter_lua_bridge/performance.html);
the newest measurements are shown [as charts](https://yang-lile.github.io/script_engine_benchmarks/),
and can be repeated with
[`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks).

## Documentation

| Goal | Page |
| --- | --- |
| To keep a slow or untrusted script from blocking the UI | [A background isolate](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html#a-background-isolate) (`LuaWorker`) |
| To let Lua wait for a Dart `Future` | [Asynchronous Dart functions](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html#asynchronous-dart-functions), or `Future` methods in a [contract](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html#asynchronous-methods) |
| To load Lua from a server | [Loading Lua at runtime](https://yang-lile.github.io/flutter_lua_bridge/dynamic-lua.html), and [Store compliance](https://yang-lile.github.io/flutter_lua_bridge/store-compliance.html) first: this part is experimental |
| To use another Lua release (5.3, 5.4 or 5.5) | [Choosing the Lua source](https://yang-lile.github.io/flutter_lua_bridge/lua-source.html) |
| To fix a build or an installation that fails | [Troubleshooting](https://yang-lile.github.io/flutter_lua_bridge/troubleshooting.html) |

The complete documentation is at
[yang-lile.github.io/flutter_lua_bridge](https://yang-lile.github.io/flutter_lua_bridge/),
also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/) (中文).
