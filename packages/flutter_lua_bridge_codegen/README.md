# flutter_lua_bridge_codegen

`build_runner` builders for
[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge): describe
an API in Dart, implement it in Teal or Lua, and call it with generated, typed
code in both directions. Teal is compiled by a bundled compiler; no Lua
toolchain is installed and only Lua is shipped.

Why describe the API as a contract instead of calling Lua by name:

- **The two sides cannot drift apart.** Both are generated from one Dart
  file; a renamed method or a changed type fails the build, in Dart and in
  Teal, instead of crashing after release.
- **Values are checked at the boundary.** A wrong type from Lua is a
  `LuaTypeException` naming the value (`BattleApi.damage.result`), what
  was expected and what came back.
- **Each side sees its own language.** Dart gets a client that
  `implements` your interface, with data classes and enums converted; Lua
  gets Teal declarations, so the editor completes it and the build checks
  it. A missing method is reported by name when the script loads.
- **Lua is tested without the app**, with the `run` command below.

The price is a `build_runner` step and a fixed set of types (below). For
what a contract cannot describe, `LuaRuntime` runs Lua directly; see the
[Runtime API](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/runtime-api.md).

```yaml
dependencies:
  flutter_lua_bridge: ^0.4.0
dev_dependencies:
  build_runner: ^2.17.1
  flutter_lua_bridge_codegen: ^0.4.0
```

```sh
dart run flutter_lua_bridge_codegen:init      # once: directories, build.yaml, tlconfig.lua
dart run build_runner build                   # or: watch
dart run flutter_lua_bridge_codegen:run       # run lua/test without the app
```

## How it works

1. Write a contract under `lib/bridge/`:

   ```dart
   import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

   part 'battle.g.dart';

   class Fighter {
     const Fighter({required this.attack, required this.defense});
     final int attack;
     final int defense;
   }

   @LuaApi(module: 'battle')            // implemented in Lua, called from Dart
   abstract class BattleApi {
     int calculateDamage(Fighter attacker, Fighter defender);
   }

   @DartApi(module: 'host')             // implemented in Dart, called from Lua
   abstract class HostApi {
     void log(String message);
   }
   ```

2. Implement it in `lua/src/battle.tl`, type checked against the generated
   declarations:

   ```lua
   local bridge = require("battle_bridge")
   local host = bridge.getHostApi()

   local implementation: bridge.BattleApi = {
     calculateDamage = function(attacker: bridge.Fighter, defender: bridge.Fighter): integer
       host.log("attack")
       return math.max(0, attacker.attack - defender.defense)
     end,
   }
   return bridge.bindBattleApi(implementation)
   ```

3. Call it from Dart:

   ```dart
   final lua = LuaRuntime.create();
   registerHostApi(MyHost(), runtime: lua);
   final battle = BattleApiClient.load(
     runtime: lua,
     source: await rootBundle.loadString('assets/lua/battle.lua'),
   );
   final damage = battle.calculateDamage(attacker, defender); // int
   ```

## What you write and what is generated

```text
my_app/
├── pubspec.yaml                  you      add `assets/lua/` under flutter: assets:
├── build.yaml                    init     then yours; adds lua/** to the build
├── tlconfig.lua                  init     then yours; for the editor and `run`
├── lib/
│   ├── bridge/
│   │   ├── battle.dart           you      the contract
│   │   └── battle.g.dart         builder  BattleApiClient, registerHostApi, codecs
│   └── ...                       you      app code, and the Dart class implementing HostApi
├── lua/
│   ├── src/battle.tl             you      the implementation (.tl or .lua)
│   ├── test/main.tl, *_test.tl   you      Lua-side tests (init writes main.tl)
│   └── types/battle_bridge.d.tl  builder  what require("battle_bridge") returns
└── assets/lua/battle.lua         builder  compiled Lua, the only Lua shipped
```

- **You write** the contract, the Lua/Teal implementation of every `@LuaApi`
  interface, a Dart class implementing every `@DartApi` interface, and the
  Lua-side tests.
- **The builder writes** `*.g.dart`, `lua/types/` and `assets/lua/`. Never
  edit them: a contract change regenerates the first two, a change under
  `lua/src` regenerates `assets/lua`. Keep `build_runner watch` running while
  you work, and commit the generated files like any `*.g.dart`, so the app
  builds without running the generator first.
- **Not a file**: the `<name>_bridge` Lua module (`bindBattleApi`,
  `getHostApi`) is embedded in `battle.g.dart` and loaded into the runtime
  by the client; only its declarations exist under `lua/types/`.

Supported types are `bool`, `int`, `double`, `String`, enums, your own data
classes, `List<T>`, `Map<String, T>` and their nullable forms.

## Failures

`BattleApiClient implements BattleApi`: a method returns the declared type,
and a failed call throws `LuaBridgeException`. Its `status` says what went
wrong:

| `status` | Meaning | Read |
| --- | --- | --- |
| `syntax`, `runtime` | The Lua script is wrong | `message`, `traceback` |
| `type` | A value does not match the contract (`LuaTypeException`) | `path`, `expected`, `actual` |
| `host` | A Dart function that Lua called threw | `cause` |
| `memory`, `interrupted` | A limit the application set was reached | |

The part file also contains `battleContractFingerprint`, a hash of the
contract as a Lua script sees it, for apps that load scripts from a server.

## More

- [Getting started](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/getting-started.md):
  the whole workflow step by step, with what each step does and why.
- [Loading Lua at runtime](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/dynamic-lua.md):
  delivering scripts from a server, the conditions they must meet, and a
  safe way to swap them in.
- [Code generator reference](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/codegen-guide.md):
  generated API, contract rules, interface inheritance, `build.yaml` options,
  `tlconfig.lua`, the `run` command and the bundled Teal compiler.
- [Example app](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example):
  a card battle game, a page of script errors and a benchmark.
