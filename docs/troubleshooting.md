# Troubleshooting

What to check when the install, the native build or the generator fails.
The list is short because few people have reported problems so far: if
yours is not here, please open an issue with the output of
`flutter doctor -v`, the target platform and the failing command run with
`-v`.

## `pub add` installs 0.1.x, or the documented API does not exist

**Signs:** `pubspec.yaml` gets `flutter_lua_bridge: ^0.1.1`; a generated
method returns `LuaCallResult<int>` where the documentation shows `int`;
a class from the documentation is missing.

- **Flutter is too old.** The current packages need Flutter 3.47
  (Dart 3.13). pub does not fail on an older SDK: it quietly picks the
  newest release that still accepts it. Run `flutter --version`, then
  `flutter upgrade` and `flutter pub upgrade --major-versions`.
- **You are reading `main`.** The repository's `main` branch can describe
  changes that are not published yet. Read the README on the pub.dev page
  of the version in your `pubspec.lock`, or the repository at the tag
  `<package>/<version>`.

Flutter releases before 3.47 are not maintained and not tested, and that
floor moves up over time. Keeping Flutter current is part of using these
packages.

## The native build fails

The runtime compiles Lua from the C sources it bundles, in a Flutter build
hook (native assets). The hook uses the C toolchain that Flutter already
needs for the platform, and never downloads anything. Most projects need
no setup; when the build still fails, the toolchain is usually missing or
incomplete.

1. Run `flutter doctor -v` and fix what it reports for the platform you
   build for.
2. Check the compiler of that platform:

   | Target | Needs | Typical fix |
   | --- | --- | --- |
   | iOS, macOS | Xcode and its command line tools | Install Xcode, open it once, `xcode-select --install` |
   | Android | The Android NDK | Android Studio → SDK Manager → SDK Tools → NDK; accept the licenses with `flutter doctor --android-licenses` |
   | Linux | clang or gcc | `sudo apt install clang` (or your distribution's package) |
   | Windows | Visual Studio with "Desktop development with C++" | Add the workload in the Visual Studio Installer |

3. Build again with `-v` (`flutter build apk -v`, `flutter test -v`): the
   output of the hook, with the compiler's own error, is in the log.
4. If the toolchain is fine and the error persists, the hook's cache may be
   stale: run `flutter clean`, delete `.dart_tool/`, then `flutter pub get`
   and build again.

A build that only fails with a setting under `hooks: user_defines:` is
described in [Choosing the Lua source](lua-source.md): the hook names the
setting it rejects.

## `build_runner` cannot compile the build script

**Sign:** `'dart compile' does not support build hooks, use 'dart build'
instead.`

The Dart SDK is too old for a generator that depends on a package with a
build hook (seen on Flutter 3.38). Upgrade Flutter to 3.47 or later.

## Nothing appears in `assets/lua/`

- `build.yaml` does not list `lua/**` under `sources`, so `build_runner`
  never sees the files. `dart run flutter_lua_bridge_codegen:init` writes a
  working `build.yaml` and tells you what an existing one lacks.
- `lua/src/` is empty, or the Teal file has a type error: the build then
  fails with the file, line and column, and writes no Lua.

## The app does not see a change to Lua

The asset is read when the runtime loads it. A hot reload does not repeat
that; a hot restart does. Keep `dart run build_runner watch` running so the
asset is recompiled on save.

## `require` does not find a module in the app

In the app, `require` only finds modules the app has loaded. Load a helper
module with `runtime.loadModule('name', source: ...)` before the module
that requires it. (`dart run flutter_lua_bridge_codegen:run` finds
`lua/src`, `lua/types` and `lua/test` by itself, so this only shows in the
app.)

## The web

The web is not supported: Lua runs as native code through `dart:ffi`. The
supported platforms are Android, iOS, macOS, Linux and Windows.

## A call fails at runtime

Every failure is a `LuaBridgeException`; start with its `status`. The table
is in [Getting started](getting-started.md#step-9-day-to-day-workflow).
