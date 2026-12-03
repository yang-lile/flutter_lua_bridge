# Repository maintenance guide

## Architecture

This file is for the AI assistants and people who maintain this repository.
Users of the packages read `README.md` and `docs/`; an assistant that only
uses the library reads `skills/flutter-lua-bridge/SKILL.md`.

This repository is a Dart workspace with eight packages. Three are the
library and are published on pub.dev: `flutter_lua_bridge`,
`flutter_lua_bridge_codegen_annotation` and `flutter_lua_bridge_codegen`.
The other five are experiments (`publish_to: none`): the UI packages
explore writing Flutter UI in Lua, and the remote and `lua_fetch` packages
are reference code for delivery. Do not publish an experiment, and do not
describe one as production-ready.

- `packages/flutter_lua_bridge`: the bundled Lua releases (5.3, 5.4, 5.5), the
  native asset hook, the `flb` C shim, its generated bindings, the `LuaRuntime`
  Dart API and the codecs.
- `packages/flutter_lua_bridge_codegen_annotation`: contract annotations only.
- `packages/flutter_lua_bridge_codegen`: the `build_runner` builders. They
  read a Dart contract and generate its Dart part file and Teal declarations,
  and compile Teal to Lua with the bundled `tl.lua`.
- `packages/flutter_lua_bridge_ui`: widget trees from Lua. `LuaView`, the
  `flb.ui` Lua module, `LuaWidgetLibrary` registries, the `core` registry
  and `LuaStore`.
- `packages/flutter_lua_bridge_ui_material` and
  `packages/flutter_lua_bridge_ui_cupertino`: the `material` and `cupertino`
  registries with their `flb.ui.material` / `flb.ui.cupertino` Lua modules.
- `packages/flutter_lua_bridge_remote`: Lua bundles (`bundle.json`), the
  verified and cached `LuaBundleLoader` and `RemoteLuaView`.
- `packages/flutter_lua_bridge_lua_fetch`: a command that downloads a Lua
  source archive, verifies it and unpacks it into a local tree for the
  `lua_source` hook setting. The runtime's build hook never downloads, so
  the runtime does not depend on `archive` or `crypto`.

`flutter_lua_bridge_ui` is the core widget layer: it depends on the runtime
and on `package:flutter/widgets.dart` only, never on the code generator,
`material_ui`, `cupertino_ui` or `rfw`. The Cupertino package must not pull
`material_ui`, and the remote package depends on the core layer only
(`tool/ci_light.sh` checks all of this). Widget packages import
`package:material_ui` / `package:cupertino_ui`, not
`package:flutter/material.dart`.

A widget package's Lua lives in `lua/` (for example `lua/flb/ui.lua`) and is
the source of truth: `lib/src/lua_modules.dart` is generated from it with
`dart run tool/embed_lua.dart <package> <constant>` and must not be edited.
Its Teal declarations live in `lua/types/` (the module and a `prelude.d.tl`
of the globals). Keep each package's widget names identical in the Dart
registry, the name list of its Lua module (`CORE`, `MATERIAL`,
`CUPERTINO`) and the Teal declarations; `test/catalog_test.dart` checks
that and the embedded modules. `lua/test/*_test.tl` must type check and
run, and `lua/test_fail/*_test.tl` must be rejected by Teal with the
message on its `-- expect:` line (`tool/check_teal_ui.sh`).

Lua view code follows Flutter: widgets and values are globals written as in
Flutter, array entries are only Flutter positional parameters, callbacks
receive the Flutter callback parameters, and a function argument named
`*builder`/`*Builder` is a builder. Dart functions exposed to Lua
(`LuaWidgetLibrary.functions`) follow the Flutter API they wrap without
the `BuildContext`, as `Navigator.pushNamed(name, { arguments = ... })`
does. Keep new widgets, values and functions to that rule; document any
unavoidable difference in the package README.

`examples/flutter_lua_bridge_example` is one app in chapters, each adding
one ability (see its README). Chapters 6 and 7 exercise every widget
package, Lua routes and remote bundles; extend their screens
(`lua/src/ui/`) and `test/ui_gallery_test.dart` with new user-visible
features. A new ability of the library gets a chapter or joins the one it
belongs to, with a test in `test/chapters_test.dart`.

`benchmarks/` measures what the bridge and the Lua-driven UI cost
(`./tool/benchmark.sh`, see `benchmarks/README.md`). A change that may cost
time is checked against the baseline there, and a new hot path gets a
measurement.

The runtime package must not depend on the code generator. The generator
depends on the runtime: Teal is compiled by `tl.lua` running on `LuaRuntime`
in the `teal_worker` process, because a build script has no native assets.
Generated Dart code imports the runtime package only. Teal is a
development-time source language; nothing in this repository uses LuaRocks,
Cyan or a system Lua.

There is no generator command line. Generation is `dart run build_runner
build`; `bin/init.dart` only scaffolds a package, `bin/run.dart` runs
hand-written Lua and Teal entries on `LuaRuntime` without generating
anything, and `bin/teal_worker.dart` is internal to the builders. Do not add
a separate generator CLI.

## Source ownership

- Edit contract files under `examples/flutter_lua_bridge_example/lib/bridge/`
  or an application's equivalent.
- Edit Teal and Lua business logic under
  `examples/flutter_lua_bridge_example/lua/src/`, and its Lua-side tests
  under `lua/test/` (run with `dart run flutter_lua_bridge_codegen:run`).
- `tlconfig.lua` belongs at the package root (and the repository root for the
  example): the Teal language server reads it only from the opened folder.
- Do not hand-edit files with `Generated by flutter_lua_bridge` or `Do not edit`,
  nor `*.g.dart`, `lua/types/` and `assets/lua/` of the example, nor
  `test/fixtures/*.g.dart` and `test/fixtures/lua/{types,out}/` of the
  generator. Regenerate them with `tool/generate_example.sh`.
- `packages/flutter_lua_bridge_codegen/lib/src/teal/tl.lua` is the unmodified
  upstream Teal release. Never patch it; replace it with a newer release as a
  whole and update the version in the package README.
- Keep the upstream Lua releases under
  `packages/flutter_lua_bridge/third_party/lua-<release>/` byte-for-byte
  identical to the official tarballs. Never patch them; version differences
  are handled in `native/flb.c`.
- `native/flb.h` is the stable shim interface and must not expose any Lua
  type. `native/flb.c` is the only file allowed to branch on
  `LUA_VERSION_NUM`. After changing the header, regenerate
  `lib/src/flb.g.dart` with `dart run tool/ffigen.dart`.
- Keep logic in the shim: Dart code calls the generated bindings and must not
  re-implement Lua semantics.
- `flb` is the only native API and `LuaRuntime` the only Dart entry point.
  Examples, generated code and other packages go through `LuaRuntime`; do not
  add a second binding layer or import `lib/src/flb.g.dart` outside
  `lib/src/runtime.dart`.

- `skills/flutter-lua-bridge/SKILL.md` teaches AI assistants to use the
  library. Update it together with any change to the contract rules,
  generated API names, commands or file layout.

## Documentation rules

- The documentation is a book in `docs/`, built with mdBook
  (`docs/book.toml`) and published to https://yang-lile.github.io/flutter_lua_bridge/ by
  `.github/workflows/docs.yml` from each `flutter_lua_bridge/<version>`
  tag, so the site matches pub.dev. Every page is listed in
  `docs/SUMMARY.md`, in reading order; a new page goes there too.
- `docs/zh/` is the Chinese translation, a second book with the same
  pages at the same paths, except the Contributing part (English only).
  Change a page and its translation together, in the same commit; a new
  page needs both, and an entry in both `SUMMARY.md`. Code blocks are
  identical in both languages. Anchors differ: link a Chinese heading by
  its Chinese slug.
- Draw a diagram as a ```` ```mermaid ```` block, not ASCII art: the site
  (`docs/mermaid.js`) and GitHub both render it.
- The root README introduces the packages and links into `docs/`. A
  package README introduces its package (what it is, how to install it, a
  short example) and links into the documentation; the long content lives
  in `docs/`, the experiments' in `docs/experiments/`. Published package
  READMEs link to the site, since pub.dev shows them; the others use
  relative links.
- Links inside `docs/` stay inside it: a file elsewhere in the repository
  is linked by its GitHub URL. `python3 tool/check_docs.py` (part of
  `tool/ci_light.sh`) checks the summary and every link and anchor.
- User documentation leads with the typed contract and its benefits; in
  Dart that path needs only `LuaRuntime.create`, the generated
  `XxxClient.load` / `registerXxx`, and `close`. Every other use of
  `LuaRuntime` and `LuaWorker` lives in `docs/runtime-api.md`. A new
  public member goes there, and into the matching group of the
  `LuaRuntime` class comment.
- `main` is the development branch and may be ahead of pub.dev. The root
  README says so; keep that note, and keep user instructions that fetch
  from this repository (the skill install) on the newest
  `flutter_lua_bridge/<version>` tag, never on `main`.
- A breaking change on `main` makes the published READMEs wrong for
  everyone who follows a `blob/main` link from pub.dev. Release soon after
  it, and do not leave `main` in that state across unrelated work.
- Until 1.0.0 the API is not stable. Mark what breaks in the package
  changelog; no migration guide and no deprecation period are owed.
- The root README and `docs/introduction.md` list every package with its
  role and status (published or experiment). Update both,
  `docs/SUMMARY.md`, `docs/development.md` and this file when a package
  is added, published or removed.
- Platforms are Android, iOS, macOS, Linux and Windows; the web is not
  supported. The `platforms:` of every package, the root README,
  `docs/introduction.md` and the tags on pub.dev must agree.
- The size figures in `docs/introduction.md` are measured, not estimated: an
  empty `flutter create` app against the same app creating a `LuaRuntime`,
  release builds (`flutter build apk --release --split-per-abi`,
  `flutter build ios --release --no-codesign`). Measure again when the
  bundled Lua or the shim changes noticeably, and state the Flutter and
  Lua versions.
- Delivering Lua from a server is presented as a technical exploration.
  Never write that it is production-ready or store-compliant; link
  `docs/store-compliance.md` wherever it is offered.
- `docs/troubleshooting.md` takes the failures users actually report. Add
  an entry with the literal error text when an issue shows a new one.

## Generated calls and failures

- A generated client `implements` its contract interface. A method returns
  the declared type (`T` or `Future<T>`); there are no safety levels and no
  result envelope.
- Every failure is a `LuaBridgeException`, and `status` says who has to
  change something (the table on `LuaStatus`). A value that breaks the
  contract is a `LuaTypeException` with `path`, `expected` and `actual`; an
  error raised by Lua carries the Lua `traceback`.
- The generated Lua glue only asserts that a bound table has every method.
  Values are checked once, by the Dart codecs. Do not add validators or
  `pcall` to the glue: the C shim already protects every call, and a `pcall`
  in Lua loses the traceback.

Any generator change must test a successful call and the error paths
(`test/failures_test.dart`). The generator writes a fingerprint of each
contract (`<name>ContractFingerprint`), but the bridge never compares it:
keeping the shipped Lua in step with the Dart code is the application's
concern.

## Required checks

Run the lightweight local gate before opening a pull request:

```sh
./tool/ci_light.sh
```

It covers analyzer, the builders with generated artifact drift, generator
tests, the example's Lua entries, game tests and Lua screen tests, the
widget packages' Teal samples and layering, and the widget and remote
package tests. The full release gate is:

```sh
./tool/ci.sh
```

It additionally covers the runtime tests, native bridge tests, every bundled
Lua release and the example's Flutter tests. The full gate runs from the
release-only workflow, which adds macOS and Windows smoke tests.

For focused work, run the smallest relevant checks as well:

```sh
(cd packages/flutter_lua_bridge_codegen && dart test)
(cd packages/flutter_lua_bridge_codegen && dart test -P teal-worker)   # Teal worker, own process
(cd packages/flutter_lua_bridge && dart test)
./tool/generate_example.sh --check                        # run the builders, fail on drift
python3 packages/flutter_lua_bridge/tool/test_native.py   # C tests, every bundled Lua
./tool/test_lua_versions.sh                               # runtime and generator tests, every bundled Lua
```

Any change to `native/`, `hook/` or `lib/src/hook/` must pass both multi-version commands, and
so must a change to the Teal builder or to `tl.lua`.

Before publishing, `./tool/pana.sh` must give every package full points; it
scores the packed packages locally as pub.dev does. Publishing is described
in [`docs/development.md`](docs/development.md#publishing).

The Flutter release is pinned in `.fvmrc`; use `fvm flutter` and `fvm dart`.
The workspace, the experiments and the example require that release. The
three published packages accept Dart 3.13 (Flutter 3.47), checked by
`tool/test_min_sdk.sh` and its CI job. Do not write code to work around an
older SDK or dependency major: when a dependency or a language feature
needs a newer SDK, raise the floor instead (`sdk:` constraints, the CI
job, and the requirement in the README, `docs/getting-started.md`,
`docs/troubleshooting.md` and the skill).

If native asset hooks fail locally because of stale `.dart_tool` state, repeat
the check in a clean checkout or CI runner and report the environment failure;
do not weaken runtime tests to bypass the hook.

## Pull requests and commits

- Keep runtime, codegen, example, documentation, and unrelated application
  changes in separate commits when possible.
- Do not stage with `git add .`; stage explicit paths and inspect the staged
  diff.
- Run `git diff --cached --check` before every commit.
- Generated artifacts must be updated in the same commit as the contract or
  generator change that produced them.
