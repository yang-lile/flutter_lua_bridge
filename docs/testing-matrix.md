# Project architecture and testing matrix

## Project structure

The repository is a Dart workspace with eight packages and one example:

| Area | Responsibility |
| --- | --- |
| `packages/flutter_lua_bridge` | `LuaRuntime`, the `flb` shim and its bindings, codecs, exceptions, native asset hook, and the bundled Lua releases. |
| `packages/flutter_lua_bridge_codegen_annotation` | Dependency-free annotations that describe APIs and Lua names. |
| `packages/flutter_lua_bridge_codegen` | `build_runner` builders: contract reader, model, Dart/Lua/Teal emitters, and the Teal compiler (`tl.lua`) with its worker process. |
| `packages/flutter_lua_bridge_ui` | Widget trees from Lua: `LuaView`, the `flb.ui` Lua module, the core widget registry and `LuaStore`. |
| `packages/flutter_lua_bridge_ui_material` | The Material widget registry and the `flb.ui.material` Lua module. |
| `packages/flutter_lua_bridge_ui_cupertino` | The Cupertino widget registry and the `flb.ui.cupertino` Lua module. |
| `packages/flutter_lua_bridge_remote` | Lua bundles over the network: `LuaBundleLoader` and `RemoteLuaView`. |
| `packages/flutter_lua_bridge_lua_fetch` | Downloads, verifies and unpacks a Lua source archive into a local tree for the build hook. |
| `examples/flutter_lua_bridge_example/lib/bridge` | Application contracts and their generated `.g.dart` parts. |
| `examples/flutter_lua_bridge_example/lua/src` | Editable Teal and Lua business logic. |
| `examples/flutter_lua_bridge_example/lua/types` | Generated Teal declarations. |
| `examples/flutter_lua_bridge_example/assets/lua` | Builder output consumed by Flutter as Lua assets. |
| `examples/flutter_lua_bridge_example/lib` and `examples/flutter_lua_bridge_example/test` | The example app in nine chapters (`lib/chapters`, `lib/ui`, `lib/game`), bridge scenarios, and widget/domain tests. |
| `examples/flutter_lua_bridge_example/assets/remote` | The Lua bundles that the remote chapter serves from a local HTTP server. |
| `tool` | Generation with drift check, light CI, full release CI, multi-version tests, the widget packages' Teal sample check and Lua module embedding, the Lua runner for editors, pana scoring, and Podman/act helpers. |
| `.github/workflows` | A light PR/main workflow and a release-only integration workflow (Ubuntu stages plus macOS/Windows smoke tests). |

Generated files remain derived artifacts. Contracts and Teal sources are edited
by hand; generated Dart/Lua/Teal files are refreshed by `build_runner`
(`tool/generate_example.sh`).

## Module test list

### Annotation package

- `LuaApi`, `DartApi` and `LuaName` keep the module or name they are given.

Implemented in `packages/flutter_lua_bridge_codegen_annotation/test/annotations_test.dart`.

### Runtime package

- Primitive codecs accept declared values and reject wrong types with paths.
- Nullable codecs preserve null and delegate non-null values.
- Lists require dense integer keys; maps require string keys.
- Field decoding requires a `BridgeTable`.
- A rejected value throws `LuaTypeException` with its path, the expected
  type, the actual value and `LuaStatus.type`.
- `LuaRuntime` covers execution, values and handles, errors with tracebacks,
  host functions, modules, memory limit, time limit and interrupt, and asynchronous
  Dart functions: waiting, failed futures, the places where Lua cannot
  wait, and interrupt or close while a call waits.
- Native sanitizer coverage validates the shim on every bundled Lua release.
- The build hook selects the bundled release or a local tree, rejects a
  URL, and builds the native library. `flutter_lua_bridge_lua_fetch`
  covers downloading: SHA-256 pinning, zip and tar.gz, unsafe archive
  paths, and an existing output (`test/fetch_test.dart`).

Fast codec checks are in `packages/flutter_lua_bridge/test/codecs_test.dart`,
the runtime checks in `test/lua_runtime_test.dart`, tables read as data
(what `toDart` copies and refuses, the copy limits, functions, coroutines
and userdata reached through handles, Dart data written as tables) in
`test/table_data_test.dart`, `LuaWorker` (plain
data both ways, errors, timeout and interrupt of endless loops and of
calls that wait for a future, ordering, close, memory limit, setup, program
exit and collection without close) in
`test/worker_test.dart`, the hook's source
selection in `test/lua_source_test.dart` and the hook build in
`test/hook_build_test.dart`. The multi-version and sanitizer checks remain in
the release gate.

### Code generator package

- The model renders nested nullable Dart types correctly, and the removed
  `optimization` option fails with a message that says so
  (`test/model_test.dart`).
- The reader accepts resolved contracts, including types from other libraries,
  and rejects unsupported types, names and contract shapes; emitters produce
  deterministic Dart, Lua and Teal; the client implements its interface; the
  contract fingerprint follows what a Lua script sees; builder options are
  validated (`test/generator_test.dart`).
- Against a real runtime, a generated call returns the declared type, and
  each kind of failure throws with its status: a Lua error with the Lua
  traceback, a wrong value with its path, a failing Dart function with its
  cause (`test/failures_test.dart`).
- Generated clients and host registration cover DTOs, int64, enums, nested
  collections, callbacks, re-entry, unregistering, stack restoration and
  independent runtimes (`test/runtime_test.dart`).
- The three builders run in memory with `package:build_test`
  (`testBuilder`): which inputs they take, where they write with the default
  and with custom directories, and that an invalid contract or a Teal error
  fails the build (`test/builders_test.dart`; the Teal compilation in
  `test/teal_builder_test.dart`, with the worker tests below).
- The Teal worker compiles modules, resolves `require` among sources and
  declarations, and reports type errors, syntax errors and missing modules
  (`test/teal_test.dart`, run on its own with `dart test -P teal-worker`:
  the worker's `dart run` rewrites the copied native library in place, which
  crashes a Linux test process that has already loaded it).
- The Lua runner behind `flutter_lua_bridge_codegen:run` resolves `require`
  through `tlconfig.lua`, type checks Teal entries and modules, stubs missing
  `*_bridge` modules, and reports failed assertions, type errors and
  unstubbed host calls (`test/lua_runner_test.dart`).

The fixtures under `test/fixtures` are generated by the package's own builders
and checked for drift by `tool/generate_example.sh --check`, which runs the
real `build_runner build` (and so `build.yaml`) on them and on the example.

### Widget packages

- Each package's Dart registry, Lua module and Teal declarations name the
  same widgets, and the embedded Lua modules match `lua/`
  (`test/catalog_test.dart`).
- `flutter_lua_bridge_ui`: `LuaView` renders, rebuilds only the components
  that read a changed `LuaStore` key, syncs the store both ways, decodes
  Flutter-style values and callbacks, builds `ListView.builder` lazily, and
  shows the fallback on Lua errors (`test/lua_view_test.dart`); Lua calls
  Dart functions, waits for Futures and pushes Lua routes through
  `Navigator` (`test/host_functions_test.dart`).
- The Material and Cupertino controls send their values to Lua
  (`test/material_test.dart`, `test/cupertino_test.dart`).
- `lua/test/*_test.tl` type check and run; `lua/test_fail/*_test.tl` are
  rejected by Teal with their `-- expect:` message (`tool/check_teal_ui.sh`).

### Remote package

- `LuaBundleLoader` downloads, verifies and caches versions, falls back to the
  last good one offline, skips versions marked bad or needing a missing
  library, and rejects manifests pointing outside the bundle
  (`test/loader_test.dart`).
- `RemoteLuaView` shows a bundle, marks it good after the first frame, and
  shows the fallback without one (`test/remote_view_test.dart`).

### Example

- The home page and the chapters that are Dart pages
  (`test/chapters_test.dart`): the chapter list in both languages, a Lua
  file read as configuration, Lua waiting for an asynchronous Dart
  function and its failure, every implementation of the contract, a
  `LuaWorker` computing and stopped by a timeout, and Lua display lists
  painted frame by frame and paused.
- The Lua screens and remote bundles (`test/ui_gallery_test.dart`): Lua
  routes in separate instances, the Material and Cupertino widgets, the
  lazy core list, and remote bundles (download, bad version, offline,
  built-in).
- A generated client in a `LuaWorker` (`test/typed_worker_test.dart`): a
  typed result, a wrong type with its path, a Lua error with its traceback,
  a loop stopped by the timeout, and a script that lacks a method.
- The card game (`test/game`) loads its typed card catalog, passives and
  skill effects from Lua, and checks that the same seeded battle gives the
  same events with the Dart reference formulas and with the Lua formulas.
  A deliberately faulty script shows what the exceptions report for a wrong
  result type and a runtime error, and the benchmark runs for every
  backend. Widget tests drive the game page, the arena and the script errors
  page.
- The Lua side runs alone through `flutter_lua_bridge_codegen:run`: the
  formulas, the card catalog and passives, and a module calling a stubbed
  Dart host (`lua/test`). The light gate runs it on the default Lua; the
  version stage runs it, and the basic bridge test, on every other release.
- macOS and Windows run the basic bridge and battle simulator smoke tests.
- The release gate runs the full scenario matrix: pure Lua, compiled Teal,
  dynamic Lua, and Dart-host implementations, the last with Lua waiting
  for an asynchronous Dart function.

## Execution tiers

| Tier | Trigger | Checks |
| --- | --- | --- |
| Light | Pull requests and pushes to `main` | `tool/ci.sh light`: analyzer, builders with generated artifact drift, all generator tests (including Teal on the default Lua), the runtime tests, the example's Lua entries, game tests and Lua screen tests, the Teal samples and tests of the widget and remote packages, and the widget package layering check. |
| Release integration | Published GitHub Release or manual dispatch | Full `tool/ci.sh` as parallel jobs: native sanitizer on every bundled Lua release; runtime, generator, example Lua, widget and remote package tests on the other releases; the example's bridge, scenario and chapter tests; plus macOS/Windows smoke tests. |
| Local | Developer choice | `./tool/ci_light.sh` for fast feedback, `./tool/ci.sh` before a release, or `./tool/ci_podman.sh` for workflow emulation. The example's `integration_test` (the whole app on macOS) runs only here, by hand. |

Two independent test implementations were compared before consolidating this
matrix. The final suite keeps the annotation test in the annotation package,
adopts the stronger malformed-envelope and schema parsing cases, and keeps the
runtime codec checks separate from Lua VM integration tests.
