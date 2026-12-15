# flutter_lua_bridge, step by step

One app in nine chapters. Each chapter adds one ability to the previous
ones, is a page of the app, and names the few files to read. Start at
chapter 1 and stop when you have what your app needs: chapters 1 and 2 use
only `flutter_lua_bridge`, chapter 3 adds the code generator, chapters 6
and 7 the widget and remote packages.

```sh
dart run build_runner build   # generated Dart, Teal declarations, assets/lua
flutter run
```

If you only want typed contracts, the recommended way, start at chapter 3:
chapters 1 and 2 show `LuaRuntime` used directly, without the generator.

Every chapter page shows the Lua source it runs. The app is in Chinese and
English (the globe button).

Text in Dart goes through Flutter's `gen-l10n` (`lib/l10n/*.arb`). The text
of a Lua screen is in its script, also when the script comes from a server,
so the app tells Lua the language that `Localizations` has, and the scripts
of chapters 6 and 7 write `T("中文", "English")` (see
[`lib/ui/gallery.dart`](lib/ui/gallery.dart)). The cards of the game are
data in `lua/src/cards.tl` and are in Chinese only.

| # | Chapter | What you learn | Read |
| --- | --- | --- | --- |
| 1 | Run Lua and read the results | `LuaRuntime.create`, `run`, reading globals with `lua['name']`, `LuaTable.toDart()`, calling a `LuaFunction`, an array of numbers as a `Float64List`, bytes with `luaBytes`, what the script prints with `onPrint`, where an error is with `source` and `line`, `close` | [`lib/chapters/run_lua_page.dart`](lib/chapters/run_lua_page.dart), [`lua/src/chapters/config.lua`](lua/src/chapters/config.lua) |
| 2 | Lua calls Dart functions | `lua.function`, a Dart function that returns a `Future`, `load(...).callAsync()`, a failed future as a Lua error | [`lib/chapters/dart_functions_page.dart`](lib/chapters/dart_functions_page.dart), [`lua/src/chapters/host_functions.lua`](lua/src/chapters/host_functions.lua) |
| 3 | Typed contracts | `@LuaApi` and `@DartApi`, the generated clients, Teal checked at build time, an asynchronous method, Lua tested without the app | [`lib/bridge/scenarios.dart`](lib/bridge/scenarios.dart), [`lib/chapters/contracts_page.dart`](lib/chapters/contracts_page.dart), [`lua/src/pure_teal.tl`](lua/src/pure_teal.tl), [`lua/src/dart_host.lua`](lua/src/dart_host.lua) |
| 4 | When a script fails | What `LuaBridgeException` reports for a wrong result type (the path of the value) and for a runtime error (the Lua traceback), and what a call through the bridge costs | [`lib/game/script_errors_page.dart`](lib/game/script_errors_page.dart), [`lib/game/formula_lab.dart`](lib/game/formula_lab.dart), [`lua/src/formulas_faulty.lua`](lua/src/formulas_faulty.lua) |
| 5 | A background isolate | `LuaWorker.spawn`, `run`, `call`, `timeout`; a generated client inside a worker; next to it the same work without an isolate, which freezes the UI, with the time between frames drawn as bars; `timeLimit`, which stops an endless loop on the UI isolate | [`lib/chapters/worker_page.dart`](lib/chapters/worker_page.dart), [`lib/chapters/typed_worker.dart`](lib/chapters/typed_worker.dart), [`lua/src/chapters/worker.lua`](lua/src/chapters/worker.lua) |
| 6 | Screens written in Lua | `LuaView`, the core, Material and Cupertino widget libraries, `LuaStore`, Dart functions for handlers, routes between Lua instances | [`lib/ui/gallery.dart`](lib/ui/gallery.dart), [`lua/src/ui/`](lua/src/ui) |
| 7 | Lua delivered over the network | `LuaBundleLoader`, `RemoteLuaView`, verification, the cache, a bad version, offline | [`lib/ui/remote_page.dart`](lib/ui/remote_page.dart), [`assets/remote/`](assets/remote) |
| 8 | A canvas | Lua returns a display list per frame from a `LuaWorker`, a `CustomPainter` draws it: one call per frame, plain data | [`lib/chapters/canvas_page.dart`](lib/chapters/canvas_page.dart), [`lua/src/chapters/canvas.lua`](lua/src/chapters/canvas.lua) |
| 9 | A whole app | A card battle game on a larger contract, with all of the above | [Card battle game](#card-battle-game) |

The list itself is [`lib/chapters/chapters.dart`](lib/chapters/chapters.dart).

## Where things are

| Path | Content |
| --- | --- |
| `lib/chapters/` | The home list and the pages of chapters 1, 2, 3, 5 and 8 |
| `lib/bridge/*.dart` | The contracts of chapters 3, 4 and 9; `*.g.dart` are generated clients, host registration and codecs |
| `lib/ui/` | Chapters 6 and 7 |
| `lib/game/` | Chapters 4 and 9 |
| `lua/src/` | Editable Teal and Lua: `chapters/` for chapters 1, 2, 5 and 8, `ui/` for the Lua screens, the rest for the contracts |
| `lua/types/*_bridge.d.tl` | Generated Teal declarations |
| `assets/lua/` | Compiled Teal and copied Lua, packaged as Flutter assets; written by `build_runner`, do not edit |
| `assets/remote/` | The bundles that chapter 7 serves from a local HTTP server |
| `lua/test/` | Lua-side tests and a scratch `main.tl`, run without the app |
| `tlconfig.lua` | Teal settings for the editor and the runner |

The Teal compiler is bundled in the generator; no Lua toolchain is installed
and nothing is compiled on the device. Generated files carry a `Do not edit`
header. The Lua side runs on its own with
`dart run flutter_lua_bridge_codegen:run` (add `--watch` to rerun on
changes); see [`lua/README.md`](lua/README.md).

Chapter 7 opens an HTTP server on the loopback interface. The macOS
entitlements and the Android manifest of this app allow that; an app that
only downloads bundles needs the client permission alone.

## Tests

| Test | Covers |
| --- | --- |
| `test/chapters_test.dart` | The home page and chapters 1, 2, 3, 5 and 8 |
| `test/scenarios` | Chapter 3: handwritten Lua, Teal compiled to Lua, dynamic Lua, and Lua calling Dart, also asynchronously |
| `test/bridge` | The smallest contract, `BasicApi` |
| `test/ui_gallery_test.dart` | Chapters 6 and 7: every Lua screen and the remote bundle page |
| `test/game` | Chapters 4 and 9 |
| `lua/test` | The Lua side alone, with stand-ins for the Dart functions |

`integration_test` drives the real app: `app_test.dart` a contract call and
the language switch, every battle scene with every formula backend, the
animated arena (pause, reset, leaving mid-battle), the card editor (invalid
and valid input) and the script errors page with its benchmark;
`chapters_test.dart` the widget tests of the chapters. Any uncaught
exception or Flutter error fails it:

```sh
flutter test integration_test -d macos
```

## Card battle game

The game is the example of a larger contract, `lib/bridge/battle.dart`:

| Lua module | Contract | Content |
| --- | --- | --- |
| `lua/src/cards.tl` | `CardApi` | The card catalog (`CardSpec` with enums, nested data and nullable fields), passives and skill effects |
| `lua/src/formulas.tl` | `FormulasApi` | Damage, heal and action order, as pure functions |
| `lua/src/formulas_faulty.lua` | `FormulasApi` | A buggy replacement for `formulas.lua`, for the script errors page |

`FormulasApi` implements a plain interface, `BattleFormulas`, declared in
the contract. The generated `FormulasApiClient` implements it too, and
`DartFormulas` (`lib/game/formulas.dart`) mirrors the Lua formulas in Dart.
The battle
(`lib/game/battle_simulator.dart`) only depends on `BattleFormulas`; random
numbers are drawn in Dart and passed in, so a seed replays the same battle
with every backend, which `test/game/battle_simulator_test.dart` checks.

On the game page a switch selects Dart or Lua for the battles, which can be
animated or simulated instantly with their run time. The script errors page
calls every formula once, with the correct or the faulty script, shows what
each exception says, and runs a benchmark of both backends in a background
isolate.

在 macOS 上可用下面的脚本构建。它会先生成 Flutter 配置并安装 CocoaPods，
然后依次构建 Pods 和 Runner，避开 Xcode 27 对 Flutter workspace 的兼容问题：

```sh
bash tools/build_macos.sh debug
```
