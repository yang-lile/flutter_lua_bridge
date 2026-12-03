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
> `main` is the development branch, so it can describe changes that are not
> published yet. The [documentation site](https://yang-lile.github.io/flutter_lua_bridge/)
> is built from the newest release, like the pages on pub.dev.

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
| [`flutter_lua_bridge_ui`](docs/experiments/ui.md) | Writing Flutter UI in Lua: `LuaView`, reactive components, the core widget registry |
| [`flutter_lua_bridge_ui_material`](docs/experiments/ui-material.md) | Material widgets and `Colors` for it |
| [`flutter_lua_bridge_ui_cupertino`](docs/experiments/ui-cupertino.md) | Cupertino widgets and `CupertinoColors` for it |
| [`flutter_lua_bridge_remote`](docs/experiments/remote.md) | A reference for delivering Lua over the network: bundles that are verified, cached and rolled back, `RemoteLuaView` |
| [`flutter_lua_bridge_lua_fetch`](docs/experiments/lua-fetch.md) | A reference for fetching sources: downloads and verifies a Lua source archive into a local tree for the build hook |

> [!WARNING]
> **Delivering Lua from a server is a technical exploration.** Neither
> `flutter_lua_bridge_remote` nor [Loading Lua at runtime](docs/dynamic-lua.md)
> is a guarantee that it is fit for production or that an app using it
> complies with the rules of an app store. Read
> [Store compliance](docs/store-compliance.md) before shipping it.

## Platforms

Android, iOS, macOS, Linux and Windows. The web is not supported: Lua runs
as native code through `dart:ffi`. The runtime adds about 0.35 MB to a
release app; the measurements are in the
[introduction](docs/introduction.md#platforms).

## Documentation

Read it at **[yang-lile.github.io/flutter_lua_bridge](https://yang-lile.github.io/flutter_lua_bridge/)**
([中文](https://yang-lile.github.io/flutter_lua_bridge/zh/)), or as Markdown
under [`docs/`](docs/SUMMARY.md) ([`docs/zh/`](docs/zh/SUMMARY.md)):

| Part | Pages |
| --- | --- |
| Start | [Introduction](docs/introduction.md), [Getting started](docs/getting-started.md): a typed contract, step by step |
| User guide | [Code generator reference](docs/codegen-guide.md), [Runtime API](docs/runtime-api.md) (`LuaRuntime` without the generator), [Choosing the Lua source](docs/lua-source.md), [Troubleshooting](docs/troubleshooting.md), [Using it with an AI assistant](docs/ai-assistant.md) |
| Lua delivered at runtime | [Loading Lua at runtime](docs/dynamic-lua.md), [Store compliance](docs/store-compliance.md) |
| Experiments | [Lua UI](docs/experiments/ui.md), [Material](docs/experiments/ui-material.md) and [Cupertino](docs/experiments/ui-cupertino.md) widgets, [Remote bundles](docs/experiments/remote.md), [Lua source archives](docs/experiments/lua-fetch.md) |
| Contributing | [Developing this repository](docs/development.md), [Testing matrix](docs/testing-matrix.md), [Architecture (中文)](docs/architecture.md), [Generator design (中文)](docs/codegen-design.md) |

## Examples

- [`examples/flutter_lua_bridge_example`](examples/flutter_lua_bridge_example):
  one app in nine chapters, from running a Lua file to a card battle game.
- [`benchmarks`](benchmarks): what the bridge and a Lua-driven UI cost.
- [Lua Studio](https://github.com/yang-lile/lua_studio), a separate
  repository: write Lua apps on an Android phone with these packages.
