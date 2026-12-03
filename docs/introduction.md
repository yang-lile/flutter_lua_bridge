# flutter_lua_bridge

A typed, synchronous Dart/Lua bridge for Flutter. Describe an API in Dart,
implement it in Teal or Lua, and call it in both directions through
generated code. Lua 5.3, 5.4 and 5.5 are bundled and compiled from source;
no Lua toolchain is installed, and only Lua is shipped with the app.

This site describes the newest release on pub.dev. The `main` branch of
the [repository](https://github.com/yang-lile/flutter_lua_bridge/) may be ahead of it.

> **Flutter 3.47 (Dart 3.13) or later, and keep it current.** The library
> is developed on the newest stable Flutter; 3.47 is the oldest release it
> is tested on, and that floor moves up without notice. Below it,
> `flutter pub add` quietly resolves an old 0.1.x release that this
> documentation does not describe. The experiments need the newest stable
> Flutter.

## Where to start

- **Most apps:** [Getting started](getting-started.md). A typed contract,
  step by step; in Dart you call four things.
- **Running Lua without the generator**, or what a contract cannot
  describe: [Runtime API](runtime-api.md).
- **Something fails** while installing or building:
  [Troubleshooting](troubleshooting.md).

## Packages

**The library** is three packages, published on pub.dev:

| Package | Role |
| --- | --- |
| [`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge) | The runtime, shipped with the app: `LuaRuntime`, `LuaWorker`, codecs and the build hook that compiles Lua |
| [`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen) | The generator, a dev dependency: `build_runner` builders for Dart clients and Teal declarations, the Teal compiler, the `init` and `run` commands |
| [`flutter_lua_bridge_codegen_annotation`](https://pub.dev/packages/flutter_lua_bridge_codegen_annotation) | `@LuaApi`, `@DartApi` and `@LuaName`. The runtime re-exports them, so an app does not depend on it directly |

Until 1.0.0 the API is not stable: any release may change it, and the
changelog of each package marks what breaks.

**Experiments** live in the repository only. They are not on pub.dev, may
change or disappear without notice, and are **not recommended for
production**. Read them as explorations and reference code:

| Package | What it explores |
| --- | --- |
| [`flutter_lua_bridge_ui`](experiments/ui.md) | Writing Flutter UI in Lua: `LuaView`, reactive components, the core widget registry |
| [`flutter_lua_bridge_ui_material`](experiments/ui-material.md) | Material widgets and `Colors` for it |
| [`flutter_lua_bridge_ui_cupertino`](experiments/ui-cupertino.md) | Cupertino widgets and `CupertinoColors` for it |
| [`flutter_lua_bridge_remote`](experiments/remote.md) | A reference for delivering Lua over the network: bundles that are verified, cached and rolled back, `RemoteLuaView` |
| [`flutter_lua_bridge_lua_fetch`](experiments/lua-fetch.md) | A reference for fetching sources: downloads and verifies a Lua source archive into a local tree for the build hook |

> **Delivering Lua from a server is a technical exploration.** Neither
> `flutter_lua_bridge_remote` nor [Loading Lua at runtime](dynamic-lua.md)
> is a guarantee that it is fit for production or that an app using it
> complies with the rules of an app store. Read
> [Store compliance](store-compliance.md) before shipping it.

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

## Examples

- [The example app](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example):
  one app in nine chapters. Chapter 3 starts the typed contracts; chapters
  1 and 2 use `LuaRuntime` directly; the last one is a card battle game
  that uses it all.
- [Benchmarks](https://github.com/yang-lile/flutter_lua_bridge/tree/main/benchmarks): what the bridge and a Lua-driven
  UI cost, as numbers compared with a baseline.
- [Lua Studio](https://github.com/yang-lile/lua_studio), a separate
  repository: write Lua apps on an Android phone with these packages, run
  them, and package them as APKs signed on the device, like AndroLua.
