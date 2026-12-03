# flutter_lua_bridge

A typed, synchronous Dart/Lua bridge for Flutter. Describe an API in Dart,
implement it in Teal or Lua, and call it in both directions through generated
code. Lua 5.3, 5.4 and 5.5 are bundled and compiled from source; no Lua
toolchain is installed, and only Lua is shipped with the app.

> [!IMPORTANT]
> **Flutter 3.47 (Dart 3.13) or later, and keep it current.** The library
> is developed on the newest stable Flutter; 3.47 is the oldest release
> it is tested on, and that floor moves up without notice. Below it,
> `flutter pub add` quietly resolves an old 0.1.x release that this
> documentation does not describe; run `flutter upgrade` first. The
> experiments need the newest stable Flutter.

> [!NOTE]
> `main` is the development branch, so this page can describe changes that
> are not published yet. For the release you have installed, read the page
> of the package on pub.dev, or the tag `<package>/<version>` of this
> repository.

## Packages

**The library** is three packages, published on pub.dev:

| Package | Role |
| --- | --- |
| [`flutter_lua_bridge`](packages/flutter_lua_bridge) ([pub.dev](https://pub.dev/packages/flutter_lua_bridge)) | The runtime, shipped with the app: `LuaRuntime`, `LuaWorker`, codecs and the build hook that compiles Lua |
| [`flutter_lua_bridge_codegen`](packages/flutter_lua_bridge_codegen) ([pub.dev](https://pub.dev/packages/flutter_lua_bridge_codegen)) | The generator, a dev dependency: `build_runner` builders for Dart clients and Teal declarations, the Teal compiler, the `init` and `run` commands |
| [`flutter_lua_bridge_codegen_annotation`](packages/flutter_lua_bridge_codegen_annotation) ([pub.dev](https://pub.dev/packages/flutter_lua_bridge_codegen_annotation)) | `@LuaApi`, `@DartApi` and `@LuaName`. The runtime re-exports them, so an app does not depend on it directly |

Until 1.0.0 the API is not stable: any release may change it, and the
changelog of each package marks what breaks.

**Experiments** live in this repository only. They are not on pub.dev, may
change or disappear without notice, and are **not recommended for
production**. Read them as explorations and reference code:

| Package | What it explores |
| --- | --- |
| [`flutter_lua_bridge_ui`](packages/flutter_lua_bridge_ui) | Writing Flutter UI in Lua: `LuaView`, reactive components, the core widget registry |
| [`flutter_lua_bridge_ui_material`](packages/flutter_lua_bridge_ui_material) | Material widgets and `Colors` for it |
| [`flutter_lua_bridge_ui_cupertino`](packages/flutter_lua_bridge_ui_cupertino) | Cupertino widgets and `CupertinoColors` for it |
| [`flutter_lua_bridge_remote`](packages/flutter_lua_bridge_remote) | A reference for delivering Lua over the network: bundles that are verified, cached and rolled back, `RemoteLuaView` |
| [`flutter_lua_bridge_lua_fetch`](packages/flutter_lua_bridge_lua_fetch) | A reference for fetching sources: downloads and verifies a Lua source archive into a local tree for the build hook |

> [!WARNING]
> **Delivering Lua from a server is a technical exploration.** Neither
> `flutter_lua_bridge_remote` nor [Loading Lua at runtime](docs/dynamic-lua.md)
> is a guarantee that it is fit for production or that an app using it
> complies with the rules of an app store. Read
> [Store compliance](docs/store-compliance.md) before shipping it.

## Platforms

| Android | iOS | macOS | Linux | Windows | Web |
| :---: | :---: | :---: | :---: | :---: | :---: |
| ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |

These are the platforms each package declares, and the ones pub.dev lists.
The web is not supported: Lua runs as native code through `dart:ffi`.

**Size.** The runtime adds about 0.35 MB to a release app: +353 KB to an
arm64 Android APK (+338 KB for armeabi-v7a, +328 KB for x86_64) and about
+0.4 MB to an unsigned iOS `Runner.app`. Measured with Flutter 3.50.1 and
Lua 5.4, as an empty `flutter create` app against the same app creating a
`LuaRuntime`. The generator and Teal are not shipped.

## Quick start

The quick start is the recommended way: a typed contract, from which the
generator writes both sides, so a mismatch between Dart and Lua fails the
build instead of the app. Why that pays off, and when to run Lua directly
instead, is on the
[`flutter_lua_bridge` page](packages/flutter_lua_bridge/README.md#the-usual-way-a-typed-contract);
the direct way is the [Runtime API](docs/runtime-api.md).

The full walkthrough, with what each step does and why, is
[Getting started](docs/getting-started.md); when a step fails, see
[Troubleshooting](docs/troubleshooting.md). In short (Flutter 3.47 or later):

1. **Add the packages.** The runtime ships with the app; the generator only
   runs at development time.

   ```sh
   flutter pub add flutter_lua_bridge
   flutter pub add dev:build_runner dev:flutter_lua_bridge_codegen
   ```

2. **Scaffold.** `init` creates `lib/bridge/`, `lua/src/`, `lua/test/`,
   `assets/lua/`, a `build.yaml` that lets `build_runner` read `lua/`, and a
   `tlconfig.lua` for the Teal editor support. Then list the compiled Lua as
   an asset, so it ships with the app.

   ```sh
   dart run flutter_lua_bridge_codegen:init
   ```

   ```yaml
   # pubspec.yaml
   flutter:
     assets:
       - assets/lua/
   ```

3. **Describe the API in Dart.** The contract is the single source of both
   sides: `@LuaApi` is implemented in Lua and called from Dart, `@DartApi`
   the other way round.

   ```dart
   // lib/bridge/battle.dart
   import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

   part 'battle.g.dart';

   @LuaApi(module: 'battle')
   abstract class BattleApi {
     int damage(int attack, int defense);
   }
   ```

4. **Generate.** This writes `battle.g.dart` (the typed client) and
   `lua/types/battle_bridge.d.tl` (the Teal types of the contract). Keep
   `dart run build_runner watch` running while you work.

   ```sh
   dart run build_runner build
   ```

5. **Implement it in Teal** (or plain Lua). The build type-checks it
   against the contract and compiles it to `assets/lua/battle.lua`; a type
   error fails the build with its line and column. The module must return
   `bindBattleApi(...)`, which checks that every method is present.

   ```lua
   -- lua/src/battle.tl
   local bridge = require("battle_bridge")
   return bridge.bindBattleApi({
     damage = function(attack: integer, defense: integer): integer
       return math.max(0, attack - defense)
     end,
   })
   ```

6. **Test the Lua side** without the app: `dart run
   flutter_lua_bridge_codegen:run` runs every `lua/test/*_test.tl`.

7. **Call it from Dart.** The client implements `BattleApi`: a call returns
   the declared type, and a failure throws a `LuaBridgeException` whose
   `status` says what went wrong.

   ```dart
   final lua = LuaRuntime.create(); // sandboxed: no io, os or debug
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

8. **Run** with `flutter run`. A build hook compiles Lua 5.4 for the target
   platform; only the Lua in `assets/lua/` is shipped.

The Lua source can also come from a server. That is an exploration, not a
promise of store compliance (see the warning above): a delivered script
must implement the same contract the app was built with, and
[Loading Lua at runtime](docs/dynamic-lua.md) lists the conditions and a
safe way to swap scripts.

| You write | The builder generates (never edit) |
| --- | --- |
| `lib/bridge/battle.dart`: the contract | `lib/bridge/battle.g.dart`: client, host registration, codecs |
| `lua/src/battle.tl` (or `.lua`): the implementation | `lua/types/battle_bridge.d.tl`: Teal declarations |
| Dart classes implementing `@DartApi` interfaces | `assets/lua/battle.lua`: the compiled Lua that ships |
| `lua/test/*_test.tl`: Lua-side tests | |

## Using it with an AI assistant

[`skills/flutter-lua-bridge/SKILL.md`](skills/flutter-lua-bridge/SKILL.md)
teaches an AI coding assistant to integrate and use this library: what to
write, what to regenerate, and the contract rules. For Claude Code, copy the
directory of the newest release into your project (not `main`, which may be
ahead of the packages you install):

```sh
repo=https://github.com/yang-lile/flutter_lua_bridge
tag=$(git ls-remote --tags --refs --sort=-v:refname "$repo" 'flutter_lua_bridge/*' \
  | head -n 1 | cut -f 2 | sed 's#refs/tags/##')
git clone --quiet --depth 1 --branch "$tag" "$repo" .flb-skill
mkdir -p .claude/skills
cp -R .flb-skill/skills/flutter-lua-bridge .claude/skills/
rm -rf .flb-skill
echo "installed the skill of $tag"
```

The skill describes that release, so install the same version of the
packages, on a current Flutter, and run the commands again after
upgrading them.

Other assistants can read the same file as instructions.

## Examples

- [`examples/flutter_lua_bridge_example`](examples/flutter_lua_bridge_example):
  one app in nine chapters, to read in order: run a Lua file and read its
  values, Dart functions for Lua (also asynchronous), typed contracts with
  Teal, what a failing script reports, `LuaWorker`, screens written in Lua, remote
  bundles, a canvas drawn from Lua display lists, and a card battle game
  that uses it all.
- [`benchmarks`](benchmarks): what the bridge and a Lua-driven UI cost, as
  numbers compared with a baseline (`./tool/benchmark.sh`).
- [Lua Studio](https://github.com/yang-lile/lua_studio), a separate
  repository: write Lua apps on an Android phone with these packages, run
  them, and package them as APKs signed on the device, like AndroLua.

## Documentation

| Document | Content |
| --- | --- |
| [`docs/getting-started.md`](docs/getting-started.md) | Step by step: what each step does and why |
| [`docs/runtime-api.md`](docs/runtime-api.md) | `LuaRuntime` without the generator: modules, Dart objects, coroutines, limits, `LuaWorker` |
| [`docs/troubleshooting.md`](docs/troubleshooting.md) | When the install, the build hook or the generator fails |
| [`docs/dynamic-lua.md`](docs/dynamic-lua.md) | Loading Lua at runtime: conditions, versioning, a safe swap |
| [`docs/store-compliance.md`](docs/store-compliance.md) | Delivered Lua and the app stores: what is and is not promised |
| [`docs/codegen-guide.md`](docs/codegen-guide.md) | Generator reference: contract rules, options, the `run` command |
| [`docs/lua-source.md`](docs/lua-source.md) | Choosing the Lua release or source |
| [`docs/codegen-design.md`](docs/codegen-design.md) | Design of the generator (Chinese) |
| [`docs/architecture.md`](docs/architecture.md) | How the packages and the generated files fit together (Chinese) |
| [`docs/development.md`](docs/development.md) | Checks, CI, VS Code and publishing for contributors |
| [`docs/testing-matrix.md`](docs/testing-matrix.md) | What each test tier covers |
