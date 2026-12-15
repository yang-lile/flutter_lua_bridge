# flutter_lua_bridge_codegen

The code generator for
[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge), as
`build_runner` builders. You declare an API as a Dart abstract class and
implement it in Teal or Lua. The generator writes typed code for calls in
both directions: from Dart to Lua and from Lua to Dart. A bundled compiler
compiles Teal, so no Lua toolchain has to be installed, and the app
contains only Lua.

The documentation calls the Dart abstract class a *contract*: a type
specification that both languages must satisfy. Compared with calling Lua
functions by name, it has these advantages:

- **Dart and Lua stay consistent.** Both sides are generated from one
  Dart file. If a method is renamed or a type is changed, the build fails
  in Dart and in Teal. The mismatch is found at build time, not in a
  released app.
- **Values are checked when they cross between the languages.** A value
  of the wrong type from Lua causes a `LuaTypeException`. The exception
  names the value (`BattleApi.damage.result`), the expected type and the
  actual value.
- **Each side is written in its own language, with types.** Dart gets a
  client that `implements` your interface and converts data classes and
  enums. Lua gets Teal declarations, so the editor completes the code and
  the build type checks it. A method that the script does not implement
  is reported by name when the script is loaded.
- **Lua can be tested without starting the app**, with the `run` command
  shown below.

Requirements and limits: the project needs a `build_runner` step, and an
interface can use only these types: `bool`, `int`, `double`, `String`,
`Uint8List`, enums, data classes, `List<T>`, `Map<String, T>` and their
nullable forms. For code that these types cannot describe, `LuaRuntime`
runs Lua directly; see the
[Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html).

```yaml
dependencies:
  flutter_lua_bridge: ^0.5.0
dev_dependencies:
  build_runner: ^2.17.1
  flutter_lua_bridge_codegen: ^0.5.0
```

```sh
dart run flutter_lua_bridge_codegen:init      # once: directories, build.yaml, tlconfig.lua
dart run build_runner build                   # or: watch
dart run flutter_lua_bridge_codegen:run       # run lua/test without the app
```

## How it works

1. Declare the interface in a file under `lib/bridge/`:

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

2. Implement it in `lua/src/battle.tl`. The build type checks this file
   against the generated declarations:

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

The client `implements BattleApi`. A call that fails throws a
`LuaBridgeException`; its `status` identifies the kind of failure.

## Documentation

On the documentation site, also [in Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/) (中文):

- [Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html): the complete workflow step
  by step, the files you write and the files that are generated, and the
  meaning of each failure.
- [Code generator reference](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html): supported types and
  rules, asynchronous methods, interface inheritance, `build.yaml` options,
  `tlconfig.lua`, the `run` command and the bundled Teal compiler.
- [Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html): `LuaRuntime`, for code that a
  typed interface cannot describe.
- [Loading Lua at runtime](https://yang-lile.github.io/flutter_lua_bridge/dynamic-lua.html): loading scripts from
  a server (experimental; read
  [Store compliance](https://yang-lile.github.io/flutter_lua_bridge/store-compliance.html) first).
- [Example app](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example):
  nine chapters, from a first Lua script to a card battle game.
