# Getting started

This guide adds a battle formula written in Teal (typed Lua) to a Flutter
app. Dart calls the formula, the formula calls back into Dart, and both
directions go through code generated from one Dart contract.

This is the recommended way to use the library. Running Lua without a
contract is in the [Runtime API](runtime-api.md); you don't need it here. A
plain Dart package works the same way: use `dart` where the guide says
`flutter`, and read the Lua from a file instead of the asset bundle.

```mermaid
flowchart TB
  contract["<b>2 · Write the contract</b><br/>lib/bridge/battle.dart"]
  subgraph dart["Dart side"]
    gdart["battle.g.dart<br/>BattleApiClient, registerHostApi,<br/>converters, the Lua glue"]
    service["<b>6 · Call it from Dart</b><br/>lib/battle_service.dart"]
  end
  subgraph luaside["Lua side"]
    dtl["lua/types/battle_bridge.d.tl<br/>the contract's Teal types"]
    impl["<b>4 · Implement it in Teal</b><br/>lua/src/battle.tl<br/><b>5 · Test it</b>: lua/test/battle_test.tl"]
    lua["assets/lua/battle.lua<br/>plain Lua"]
  end
  runtime["<b>7 · Run it</b>: one LuaRuntime in the app"]
  contract -- "3 · generates" --> gdart
  contract -- "3 · generates" --> dtl
  gdart -- "used by" --> service
  dtl -- "require" --> impl
  impl -- "type checks, compiles" --> lua
  service -- "BattleApiClient.load" --> runtime
  lua -- "an asset" --> runtime
  classDef generated stroke-dasharray: 5 5
  class gdart,dtl,lua generated
```

Bold boxes are what you write; dashed ones are generated, on every save.
The app ships the generated Dart and `assets/lua/`; the contract's Teal
types, the generator and `lua/src` stay on your machine.

## 1. Set up

You need:

- **Flutter 3.47 or later.** With an older one, `flutter pub add` quietly
  installs an old 0.1.x release that this guide doesn't describe.
- **Android, iOS, macOS, Linux or Windows.** The web isn't supported.
- **The C toolchain Flutter already uses** for those platforms (Xcode, the
  Android NDK, clang or gcc, Visual Studio). A build hook compiles Lua with
  it; if that fails, see [Troubleshooting](troubleshooting.md).

```sh
flutter pub add flutter_lua_bridge
flutter pub add dev:build_runner dev:flutter_lua_bridge_codegen
dart run flutter_lua_bridge_codegen:init
```

`init` creates `lib/bridge/`, `lua/src/`, `lua/test/`, `lua/types/` and
`assets/lua/`, a `build.yaml` that lets `build_runner` read `lua/`, and a
`tlconfig.lua` for Teal in the editor. It never overwrites a file, and it
ends with what it left for you. Here that is shipping the compiled Lua, in
`pubspec.yaml`:

```yaml
flutter:
  assets:
    - assets/lua/
```

*Optional:* a Teal extension for your editor ("Teal Language Support" in
VS Code) shows type errors while you type.

## 2. Write the contract

`lib/bridge/battle.dart`:

```dart
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'battle.g.dart';

/// A data class: Lua sees a table with these fields.
class Fighter {
  const Fighter({required this.name, required this.attack, required this.defense});
  final String name;
  final int attack;
  final int defense;
}

/// Implemented in Lua, called from Dart.
@LuaApi(module: 'battle')
abstract class BattleApi {
  int damage(Fighter attacker, Fighter defender);
}

/// Implemented in Dart, called from Lua.
@DartApi(module: 'host')
abstract class HostApi {
  void log(String message);
}
```

A contract may use `bool`, `int`, `double`, `String`, enums, data classes
like `Fighter`, `List<T>`, `Map<String, T>`, their nullable forms, and
`Future<T>` results. Anything else fails the build with a message that
points at the declaration. The rules are in the
[code generator reference](codegen-guide.md#contract-rules).

## 3. Generate

```sh
dart run build_runner watch
```

Keep it running: it regenerates on every save of a contract or of a file
under `lua/src`. It writes `lib/bridge/battle.g.dart` (the Dart client and
the Lua glue) and `lua/types/battle_bridge.d.tl` (the Teal types of the
contract). Don't edit them, and commit them like any generated Dart file.

## 4. Implement it in Teal

`lua/src/battle.tl`:

```lua
local bridge = require("battle_bridge")
local host = bridge.getHostApi()

local implementation: bridge.BattleApi = {
  damage = function(attacker: bridge.Fighter, defender: bridge.Fighter): integer
    local result = math.max(0, attacker.attack - defender.defense)
    host.log(attacker.name .. " hits " .. defender.name .. " for " .. result)
    return result
  end,
}

return bridge.bindBattleApi(implementation)
```

- `require("battle_bridge")` is the generated glue; `bridge.Fighter` and
  `bridge.BattleApi` are the contract's types.
- `bridge.getHostApi()` is the Dart side, registered in step 6.
- `bindBattleApi` checks, when the module loads, that every method is
  there: a missing one is reported by name.

The build type checks the file against the contract and writes
`assets/lua/battle.lua`. A type error fails the build with its line and
column. Plain Lua works too (`lua/src/battle.lua`), without the checks.

## 5. Test the Lua side

`lua/test/battle_test.tl`:

```lua
local bridge = require("battle_bridge")
bridge.getHostApi().log = function(_: string) end  -- a stand-in for Dart

local battle = require("battle")
local knight: bridge.Fighter = { name = "knight", attack = 10, defense = 3 }
local slime: bridge.Fighter = { name = "slime", attack = 2, defense = 4 }

assert(battle.damage(knight, slime) == 6)
assert(battle.damage(slime, knight) == 0)
```

```sh
dart run flutter_lua_bridge_codegen:run           # every *_test.tl under lua/test
dart run flutter_lua_bridge_codegen:run --watch   # again on every save
```

It runs on the same Lua as the app, without a device or a Flutter build:
the fastest loop for business logic. An entry passes when it returns
without an error.

## 6. Call it from Dart

`lib/battle_service.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

import 'bridge/battle.dart';

class AppHost implements HostApi {
  @override
  void log(String message) => debugPrint('[lua] $message');
}

/// Owns one Lua runtime, for example for as long as a screen lives.
class BattleService {
  BattleService._(this._lua, this._battle);

  static Future<BattleService> start() async {
    final lua = LuaRuntime.create(); // sandboxed: no io, os or debug
    try {
      registerHostApi(AppHost(), runtime: lua); // before the Lua that uses it
      final battle = BattleApiClient.load(
        runtime: lua,
        source: await rootBundle.loadString('assets/lua/battle.lua'),
      );
      return BattleService._(lua, battle);
    } catch (_) {
      lua.close();
      rethrow;
    }
  }

  final LuaRuntime _lua;
  final BattleApiClient _battle;

  int damage(Fighter attacker, Fighter defender) =>
      _battle.damage(attacker, defender);

  void dispose() => _lua.close();
}
```

- `BattleApiClient` implements `BattleApi`: a call is synchronous and
  returns an `int`.
- A failing script never crashes the app. The call, or `load`, throws a
  `LuaBridgeException` (table below), which is why `start` closes the
  runtime when loading fails.
- A runtime belongs to the isolate that created it. Create it where you use
  it and close it when you are done.

One call, from `damage` until it returns:

```mermaid
sequenceDiagram
  participant S as BattleService<br/>(your Dart)
  participant C as BattleApiClient<br/>(generated)
  participant L as battle.lua<br/>(your Teal)
  participant H as AppHost<br/>(your HostApi)
  S->>C: damage(knight, slime)
  C->>L: Fighter objects as Lua tables
  L->>H: host.log("knight hits slime for 6")
  H-->>L: returns
  L-->>C: 6
  C->>C: checks the result is an int
  C-->>S: 6
  Note over C,S: A Lua error, or a value of the wrong type,<br/>throws a LuaBridgeException here
```

## 7. Run it

```sh
flutter run
```

The build hook compiles Lua 5.4 for the target; the first build per
platform takes longer. `flutter test` does the same for your machine, so
tests can load `assets/lua/battle.lua` too. A release ships the runtime,
the generated Dart and `assets/lua/`, not the generator, Teal or
`lua/src`.

## Day to day

| You change | Then |
| --- | --- |
| Lua in `lua/src/` | Run the Lua tests and hot restart (a hot reload doesn't reload assets) |
| The contract | Fix what the build reports: Teal type errors, and Dart compile errors in `AppHost` and the callers |
| A helper module (`require("formulas")`) | Load it first with `lua.loadModule('formulas', source: ...)`: in the app, `require` finds only what the app loaded |

When a call fails, start with the exception's `status`:

| `status` | Fix | Read |
| --- | --- | --- |
| `syntax`, `runtime` | The Lua script | `message`, `traceback` |
| `type` | The script or the contract | `path`, `expected`, `actual` of the `LuaTypeException` |
| `host` | Your `@DartApi` class | `cause` |
| `memory`, `interrupted` | The limits your app set | |

To build Lua 5.3 or 5.5 instead of 5.4, see
[Choosing the Lua source](lua-source.md).

## Next

- [Code generator reference](codegen-guide.md): every contract rule,
  asynchronous methods, `build.yaml` options, the `run` command.
- [Runtime API](runtime-api.md): what `LuaRuntime` does beyond a contract,
  and `LuaWorker` for scripts that must not block the UI.
- [Loading Lua at runtime](dynamic-lua.md): delivering scripts from a
  server.
- [The example app](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example):
  nine chapters, up to a card battle game.
