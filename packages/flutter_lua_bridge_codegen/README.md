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

The price is a `build_runner` step and a fixed set of types: `bool`,
`int`, `double`, `String`, enums, data classes, `List<T>`,
`Map<String, T>` and their nullable forms. For
what a contract cannot describe, `LuaRuntime` runs Lua directly; see the
[Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html).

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

The client `implements BattleApi`; a failed call throws a
`LuaBridgeException` whose `status` says what went wrong.

## Documentation

On the documentation site, also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/) (中文):

- [Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html): the whole workflow step by
  step, which files you write and which are generated, and what each
  failure means.
- [Code generator reference](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html): contract rules,
  asynchronous methods, interface inheritance, `build.yaml` options,
  `tlconfig.lua`, the `run` command and the bundled Teal compiler.
- [Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html): `LuaRuntime` for what a contract
  cannot describe.
- [Loading Lua at runtime](https://yang-lile.github.io/flutter_lua_bridge/dynamic-lua.html): delivering scripts from
  a server (a technical exploration; read
  [Store compliance](https://yang-lile.github.io/flutter_lua_bridge/store-compliance.html) first).
- [Example app](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example):
  nine chapters, from running Lua to a card battle game.
