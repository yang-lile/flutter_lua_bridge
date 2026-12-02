# Developing this repository

Rules for changing the code (source ownership, generated files, commits) are
in [`AGENTS.md`](../AGENTS.md); what each test tier covers is in
[`testing-matrix.md`](testing-matrix.md).

## SDK

The repository pins its Flutter release in `.fvmrc` (currently 3.50.1, with
Dart 3.14); run `fvm install` once and call `fvm flutter` / `fvm dart`. The
packages require that Dart release or later and track the current majors of
their dependencies: when a dependency needs a newer SDK, move `.fvmrc`, the
`environment: sdk:` constraints and the CI workflows to the newer stable
release rather than keeping compatibility with older ones.

## Checks

```sh
dart pub get
./tool/ci_light.sh      # the pull request gate
./tool/ci.sh            # the release gate: light, native, versions, example
```

`ci_light.sh` runs the analyzer, the builders with a drift check on every
generated file, the generator tests, the example's Lua entries, its game
tests and its Lua screen tests, the widget packages' Teal samples
(`tool/check_teal_ui.sh`) and layering check, and the widget and remote
package tests.
`ci.sh` adds the runtime tests, the native shim tests with ASan/UBSan on
every bundled Lua (`python3 packages/flutter_lua_bridge/tool/test_native.py`),
the runtime, generator, widget and remote package tests on every bundled Lua
release, and the example's Flutter tests. Both scripts honour `DART_CMD` and
`FLUTTER_CMD`, for example
`DART_CMD="fvm dart" FLUTTER_CMD="fvm flutter"`.

The generator's Teal worker tests run in a process of their own,
`dart test -P teal-worker`; see `packages/flutter_lua_bridge_codegen/dart_test.yaml`.

## Running the workflows locally

`actionlint` validates the workflow files. Full workflow emulation with `act`
needs a Docker-compatible daemon; with Podman, `tool/ci_podman.sh` wraps the
options:

```sh
./tool/ci_podman.sh dry-run       # parse the workflow and list its jobs
./tool/ci_podman.sh light         # run the daily lightweight workflow
./tool/ci_podman.sh release       # run the release integration workflow
```

The release workflow uses a temporary x64 Flutter configuration in the local
Podman wrapper because Flutter does not publish a Linux arm64 archive.
On Apple Silicon, the native ASan test may still fail under amd64 emulation;
use `./tool/ci.sh` on the host or the GitHub release workflow for the
authoritative native check.

## Benchmarks

`benchmarks/` measures what the bridge and the Lua-driven UI cost, and
compares the numbers with a baseline (see `benchmarks/README.md`):

```sh
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh            # numbers next to the baseline
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh --check    # fail when one is 1.5x slower
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh --update   # replace the baseline
```

Timings depend on the machine, so the gates do not run them. Run `--update`
before a change that may cost time, and `--check` after it.

## VS Code

Open the repository root. `.vscode/launch.json` (Run and Debug, F5) has:

| Configuration | What it starts |
| --- | --- |
| Example app | `examples/flutter_lua_bridge_example` on the device picked in the status bar, after regenerating its Lua with `tool/generate_example.sh` |
| Example app (profile, for the benchmark) | The same in profile mode, for meaningful numbers on the script errors page |
| Lua: run current file | The open `.tl`/`.lua` entry without an app |

`.vscode/settings.json` points the Dart extension at the SDK that fvm links
under `.fvm/` for `.fvmrc`. If the debugger
cannot attach to Lua Canvas Studio, the task "canvas: build and open
(tools/dev.sh)" builds it with Xcode and opens it. The other tasks
(Terminal > Run Task) run the Lua entries and both end-to-end tests; see
[`examples/flutter_lua_bridge_example/lua/README.md`](../examples/flutter_lua_bridge_example/lua/README.md).

## Publishing

[Melos](https://melos.invertase.dev) (a dev dependency of the workspace,
configured under `melos:` in the root `pubspec.yaml`) publishes three
packages in dependency order: `flutter_lua_bridge_codegen_annotation`,
`flutter_lua_bridge`, then `flutter_lua_bridge_codegen`. The UI and remote
packages (`flutter_lua_bridge_ui`, `flutter_lua_bridge_ui_material`,
`flutter_lua_bridge_ui_cupertino`, `flutter_lua_bridge_remote`) and
`flutter_lua_bridge_lua_fetch` are not on pub.dev: they, the example and the benchmarks are `publish_to: none` and
skipped.

```sh
dart run melos run publish:check            # dry run of every package
dart run melos run pana                     # the pub.dev score, locally; must be full
dart run melos publish --no-dry-run         # publish what pub.dev lacks
./tool/tag_release.sh <package>...          # tag the commit, one tag per published package
```

`pana` (`tool/pana.sh`) runs the analysis behind the pub.dev score on each
package exactly as it would be uploaded (`dart pub publish --to-archive`),
outside the workspace, against the newest dependency versions and the
lowest ones allowed. Packages released together resolve each other through
`tool/pana_repository.dart`, a local repository that adds the packed
versions to pub.dev's. Publish only when every package scores full points;
the script prints the full report of a package that does not.

A release of a package has the tag `<package>/<version>`, for example
`flutter_lua_bridge/0.2.0`, so that the state of every package at every
version can be found: `git tag -l 'flutter_lua_bridge/*'` lists the releases
of one package, and `git checkout flutter_lua_bridge_codegen/0.1.1` shows
the repository as that version was published. `tool/tag_release.sh` creates
the tags for the packages named, on the current commit, from the versions
in their `pubspec.yaml`; push them with `git push origin <tag>...`. Do not
use `melos publish -t`: its tags are `<package>-v<version>`. The releases
up to 0.2.0 also have the older tags `release/<version>`. Before publishing, raise `version:` in the
packages, their `^` constraints on each other, and the CHANGELOGs. The
other scripts (`dart run melos run ci:light`, `ci`, `generate`) wrap the
`tool/` scripts.
