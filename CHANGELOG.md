# Changelog

The repository root is not a package. Each package keeps its own changelog:

- [`flutter_lua_bridge`](packages/flutter_lua_bridge/CHANGELOG.md)
- [`flutter_lua_bridge_codegen_annotation`](packages/flutter_lua_bridge_codegen_annotation/CHANGELOG.md)
- [`flutter_lua_bridge_codegen`](packages/flutter_lua_bridge_codegen/CHANGELOG.md)
- [`flutter_lua_bridge_ui`](packages/flutter_lua_bridge_ui/CHANGELOG.md)
- [`flutter_lua_bridge_ui_material`](packages/flutter_lua_bridge_ui_material/CHANGELOG.md)
- [`flutter_lua_bridge_ui_cupertino`](packages/flutter_lua_bridge_ui_cupertino/CHANGELOG.md)
- [`flutter_lua_bridge_remote`](packages/flutter_lua_bridge_remote/CHANGELOG.md)
- [`flutter_lua_bridge_lua_fetch`](packages/flutter_lua_bridge_lua_fetch/CHANGELOG.md)

A release of a package has the git tag `<package>/<version>`, for example
`flutter_lua_bridge/0.2.0`.

## Since 0.4.1

### flutter_lua_bridge 0.5.0, flutter_lua_bridge_codegen 0.5.0, flutter_lua_bridge_codegen_annotation 0.3.2

- Breaking: a Lua string that is not valid UTF-8 arrives in Dart as a
  `Uint8List` instead of failing; `luaBytes()` reads the bytes of a Lua
  string in either form, and `Uint8List` is a contract type.
- `LuaRuntime.timeLimit` bounds one call into Lua on the isolate that
  made it.
- Lua code runs about twice as fast outside Windows: the interruption
  hook is installed when an interruption arrives, not all the time.
- `print` in Lua goes to Dart: `onPrint`, or Dart's `print`.
- `LuaBridgeException.source` and `line` say where an error was raised.
- Arrays of numbers cross as one block: typed lists to Lua,
  `LuaTable.toFloat64List()` and `toInt64List()` from it.
- A byte order mark is kept in a string and skipped before Lua source.
- The READMEs of the three packages are worded more plainly; the
  annotation package changes in nothing else.

### Experiments

- The UI packages and `flutter_lua_bridge_remote` are at 0.1.3, for
  `flutter_lua_bridge` 0.5.0.

### Repository

- [Performance compared with other script engines](docs/performance.md),
  measured by
  [`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks).
- A group of tests on strings by encoding: UTF-8, ill formed UTF-8,
  UTF-16, UTF-32 and the common legacy encodings.

## Since 0.3.0

What changed after `flutter_lua_bridge/0.3.0`, across the repository, and
the versions it is released in. The changelog of each package has the
details.

### flutter_lua_bridge 0.4.0, flutter_lua_bridge_codegen 0.4.0, flutter_lua_bridge_codegen_annotation 0.3.0

- Breaking: the safety levels (`O1`/`O2`/`O3`, `LuaOptimization`, the
  `optimization` option) and `LuaCallResult` are removed. A generated
  client implements its interface, returns the declared type and throws
  `LuaBridgeException`, whose `status` says what failed.
  `LuaTypeException` has `path`, `expected` and `actual`.
- Breaking: the build hook no longer downloads Lua archives, and the
  runtime drops its `archive` and `crypto` dependencies. A URL in
  `lua_source` fails the build.
- Each contract gets a generated `<name>ContractFingerprint` constant. The
  bridge does not compare it.
- The names that only generated code uses are `@internal`.
- The three packages require Dart 3.13 (Flutter 3.47) instead of Dart 3.14
  (Flutter 3.50), and declare the same platforms: Android, iOS, macOS,
  Linux and Windows. The web is not supported.

### Experiments

In this repository only, not on pub.dev, and not recommended for
production.

- `flutter_lua_bridge_ui`, `flutter_lua_bridge_ui_material`,
  `flutter_lua_bridge_ui_cupertino` and `flutter_lua_bridge_remote` 0.1.1
  require `flutter_lua_bridge` 0.4.0.
- `flutter_lua_bridge_lua_fetch` 0.1.0: fetches, verifies and unpacks a Lua
  source archive into a local tree for `lua_source`.

### Repository

- The README separates the library from the experiments, lists the
  platforms and what the runtime adds to the size of an app, and says that
  the API is not stable before 1.0.0.
- New documents: `docs/troubleshooting.md`, and `docs/store-compliance.md`
  on Lua delivered from a server, which is a technical exploration and not
  a promise of store compliance. `PROJECT_OVERVIEW.md` is now
  `docs/architecture.md`.
- The skill for AI assistants is installed from the newest release tag
  instead of `main`.
- `tool/test_min_sdk.sh` and a CI job test the published packages on
  Flutter 3.47.
- The example app shows a generated client in a `LuaWorker`
  (`lib/chapters/typed_worker.dart`), and the documentation says when to
  use a `LuaRuntime` and when a `LuaWorker`.
- The example app has one Lua formula backend, and chapter 4 shows what a
  failing script reports instead of comparing levels. It drops the unused
  `ffi` and `cupertino_icons` dependencies.

## Since 0.2.0

What changed after `flutter_lua_bridge/0.2.0`, across the repository, and
the versions it is released in. The changelog of each package has the
details. `flutter_lua_bridge_codegen_annotation` is unchanged at 0.2.0.

### flutter_lua_bridge 0.3.0

- `LuaWorker`: a runtime on a background isolate, with asynchronous `run`
  and `call`, a per-call `timeout` and `interrupt()`.
- A Dart function called from Lua may return a `Future`: Lua run with
  `LuaFunction.callAsync` waits for it, also in a `LuaWorker`.
- An idle or forgotten worker no longer keeps the program running.
- An interruption can no longer be swallowed by Lua code that catches it.

### flutter_lua_bridge_codegen 0.3.0

- Contract methods may return `Future<T>` or `Future<void>`.

### New packages

In this repository only, not on pub.dev. They require
`flutter_lua_bridge` 0.3.0.

- `flutter_lua_bridge_ui` 0.1.0: Flutter widget trees written in Lua
  (`LuaView`), with reactive stores, components, Dart functions for Lua and
  `Navigator`.
- `flutter_lua_bridge_ui_material` 0.1.0 and
  `flutter_lua_bridge_ui_cupertino` 0.1.0: Material and Cupertino widgets
  for Lua views.
- `flutter_lua_bridge_remote` 0.1.0: Lua bundles delivered over the
  network, with checksums, a versioned cache and fallbacks
  (`RemoteLuaView`).

### Repository

- One example app in nine chapters replaces the three examples: run Lua,
  Dart functions for Lua, typed contracts, safety levels, `LuaWorker`,
  screens written in Lua, remote bundles, a canvas, and the card game.
  Chapter 5 shows the same work with and without a background isolate.
- The example is in Chinese and English throughout: Dart text with
  `gen-l10n`, and the text of Lua screens and remote bundles in their
  scripts, chosen by the language of the app.
- `benchmarks/`: the cost of the bridge and of a Lua-driven UI, compared
  with a baseline (`tool/benchmark.sh`).
- The example's Android build uses Gradle 9.5, Android Gradle Plugin 9.3.1
  and Kotlin 2.4.20, which Flutter 3.50 requires.
- Release tags are `<package>/<version>` (`tool/tag_release.sh`); the
  releases up to 0.2.0 keep their `release/<version>` tags as well.
