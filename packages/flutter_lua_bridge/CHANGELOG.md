## Unreleased

- `LuaWorker.run` and `call` take `numbers: LuaWorkerNumbers.float64` (or
  `int64`): every table the call returns arrives as a `Float64List`
  (`Int64List`), copied in one block as `LuaTable.toFloat64List` copies
  it. 10000 numbers out of a worker take about a seventh of the time.
- `LuaWorker.spawn(onPrint: ...)` receives what the scripts of the worker
  print, on the isolate that spawned it, in order with the results.

## 0.5.0

- Breaking: a Lua string that is not valid UTF-8 arrives in Dart as a
  `Uint8List` instead of failing with `Lua string is not valid UTF-8`, so
  binary data (the result of `string.pack`, a hash, a file) gets out of
  Lua. Text still arrives as a `String`. `luaBytes(value)` gives the bytes
  of a Lua string in either form; use it where a value is meant as bytes,
  since bytes can be valid UTF-8 by chance. Code that reads a string with
  `as String` and receives such bytes now fails with a `TypeError` instead
  of a `LuaBridgeException`. `toDart()` copies such a string as a
  `Uint8List` too.
- A string that starts with a UTF-8 byte order mark keeps it on the way
  to Dart; it was dropped, so the string no longer had the bytes Lua
  held. Lua source that starts with one (editors on Windows write it) now
  loads, as it does with `lua` on the command line, instead of failing
  with a syntax error.
- `Uint8List` in contracts, through the new `bridgeBytes` codec: a Lua
  string holding exactly those bytes, text or not. Needs
  `flutter_lua_bridge_codegen` with the same change.
- `print` in Lua goes to Dart. `LuaRuntime.create(onPrint: ...)` and
  `lua.onPrint` receive each line a script prints; without a callback the
  line goes to Dart's `print`, where the output of the app is. Lua's own
  `print` wrote to the standard output of the process, which is not shown
  for an Android app or a release build. Creating a runtime costs the same
  as before.
- `LuaBridgeException.source` and `line`: the chunk and the line where the
  error was raised, for an editor or a log. They are read from the
  position that Lua puts at the start of the message (a syntax error has
  one too) and otherwise from the line that was running, as for an error
  object that is not a string, an interruption or a time limit. Text of
  the message itself that looks like a position is not taken for one. A `LuaWorker` carries
  them across.
- `LuaRuntime.timeLimit`, also a parameter of `LuaRuntime.create`: the
  longest that one call into Lua may run. A call that runs longer fails
  with `LuaStatus.interrupted` and the message `timed out after ...`, and
  the runtime stays usable. An endless loop on the UI isolate is now an
  error instead of a frozen app, without moving the script to a
  `LuaWorker`. The time a call waits for a `Future` is not counted.
- Lua code runs about twice as fast on Android, iOS, macOS and Linux
  (`fib(25)` in 2.7 ms instead of 6.9 ms on an Apple M-series CPU). The
  hook that let `interrupt()` and a `LuaWorker` `timeout` stop a script was
  installed all the time, which slows the Lua VM down on every
  instruction. It is now installed when an interruption or a time limit
  arrives: the thread that runs the script receives the signal `SIGURG`,
  whose handler installs the hook and passes the signal on to a handler
  that was there before. Interruptions behave as before, and take effect at
  the next Lua instruction instead of within 1000. Windows keeps the hook
  that is always installed. Build with `-DFLB_INTERRUPT_SIGNAL=<signal>` to
  use another signal.
- Arrays of numbers cross as one block. A `Float64List`, `Float32List` or
  typed list of integers given to Lua becomes a table of floats or of
  integers without a conversion per value, and
  `LuaTable.toFloat64List()` / `toInt64List()` copy the values at
  `1..#table` out the same way. For 10000 numbers that is about 20 times
  faster from Lua and 10 times faster to Lua than `toDart()` and a
  `List<double>`, and the length is not bound by the 100000 values of a
  copy by value. Lua code is unchanged: it sees a table.
- `coroutine.resume`, `coroutine.wrap` and `coroutine.close` are the
  functions of the Lua release, compiled so that the bridge knows which
  coroutine is running; their behavior is unchanged.

## 0.4.1

- Documentation only; no change to the API or its behavior.
- The documentation is a site, [yang-lile.github.io/flutter_lua_bridge](https://yang-lile.github.io/flutter_lua_bridge/), in English
  and [Chinese](https://yang-lile.github.io/flutter_lua_bridge/zh/), built from each release. The README introduces
  the package and links into it.
- The README and the `LuaRuntime` class comment lead with the typed
  contract, where an app needs only `LuaRuntime.create`, the generated
  `XxxClient.load` / `registerXxx`, and `close`. Everything else `LuaRuntime`
  and `LuaWorker` do is in the
  [Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html) page.

## 0.4.0

- Breaking: `LuaCallResult`, `LuaSuccess`, `LuaFailure`, `LuaErrorKind` and
  `LuaResultStatus` are removed together with the safety levels of
  `flutter_lua_bridge_codegen`. Every failure is a `LuaBridgeException`.
  Replace a `switch` on the result with the plain call, and catch
  `LuaBridgeException` where the application handles the failure.
- `LuaStatus.type`: a value does not match the contract. It is the status of
  `LuaTypeException`, which now has `path`, `expected` and `actual`
  (breaking for code that constructs one: the constructor takes these three
  instead of a message).
- `LuaBridgeException.toString()` starts with
  `LuaBridgeException (<status>):`, and the documentation of `LuaStatus`
  says for each status who has to change something.
- Breaking: the build hook no longer downloads Lua. `lua_source` takes a
  bundled release line or a local source tree; a URL, or the
  `lua_sha256` setting, fails the build with a pointer to
  `flutter_lua_bridge_lua_fetch`, which fetches and verifies an archive
  into a local tree once. Builds no longer reach the network.
- The package no longer depends on `archive` and `crypto`.
- The published package leaves out the C shim's sanitizer tests
  (`native/flb_test.c`) and the development scripts in `tool/`.
- The names that only generated code uses are `@internal`: the codecs
  (`BridgeCodec`, `BridgeTable`, `bridgeInt` and the other `bridge...`
  functions), `LuaBinding`,
  `BridgeHostMethod`, `LuaRuntime.bindLua` and `LuaRuntime.registerDart`.
  The analyzer now reports them in hand-written code, and in `.g.dart`
  files until they are generated again with
  `flutter_lua_bridge_codegen` 0.4.0.
- Requires Dart 3.13 (Flutter 3.47) instead of Dart 3.14 (Flutter 3.50).
  The newest stable Flutter is still the one the package is developed on.
- Requires `flutter_lua_bridge_codegen_annotation` 0.3.0.
- The lower bound of `meta` is 1.19, which `native_toolchain_c` already
  required.
- The README lists the supported platforms; the web is not supported.

## 0.3.0

Lua can now run off the UI isolate and wait for asynchronous Dart code.

- `LuaWorker`: a `LuaRuntime` on a background isolate. `LuaWorker.spawn`
  starts it with a setup function that prepares the runtime; `run` and
  `call` return Futures, execute one at a time in order, and move plain
  data both ways (a table result arrives as a `List` or `Map`; handles stay
  in the worker). A failure arrives as a `LuaBridgeException` with its
  status and traceback.
- A per-call `timeout` and `LuaWorker.interrupt()` stop runaway Lua from
  the calling isolate, an endless loop included. The worker stays usable.
- An idle worker does not keep the program running, and a worker that is
  garbage collected without `close()` is closed. `close()` remains the way
  to free a worker at a known time.
- A Dart function called from Lua may return a `Future`. Lua run with the
  new `LuaFunction.callAsync` waits for it as for a plain call, without
  blocking the isolate; a failed future raises a Lua error at the call. Lua
  that Dart runs synchronously, a coroutine that Lua created and a function
  called by a C function such as `table.sort` cannot wait: the Dart function
  raises an error that says which.
- Lua in a `LuaWorker` can wait for the asynchronous Dart functions of its
  setup; `timeout`, `interrupt()` and `close()` stop a call that waits.
- `LuaRuntime.interrupt()` and `close()` also stop the calls that wait for a
  `Future`, at once.
- Fixed: an interruption can no longer be swallowed by Lua code that
  catches it (`pcall`, `coroutine.resume`) and returns at once: the call
  fails with `LuaStatus.interrupted`.
- Fixed: an interruption that arrives while no Lua code runs no longer
  stops a later call.
- The native shim has ABI 2 (it adds `flb_yield`). The library is built by
  the package's hook as before, so an app only needs to rebuild.
- The synchronous API is unchanged.

## 0.2.0

- Require Dart 3.14 (Flutter 3.50) and the current majors of the build hook
  dependencies: `hooks` and `code_assets` 2.2, `native_toolchain_c` 0.19.6,
  `archive` 4.7.
- The native bindings are regenerated with ffigen 23; the Dart API is
  unchanged.

## 0.1.1

- Allow the current major versions of the build hook dependencies:
  `hooks` and `code_assets` 1.x or 2.x, `native_toolchain_c` up to 0.19.
- Require `archive` 4.

## 0.1.0

- Split the annotations into `flutter_lua_bridge_codegen_annotation` and the
  Dart/Lua/Teal generator into `flutter_lua_bridge_codegen`.
- Add synchronous typed DTO interop, per-runtime host registration and a protected native error boundary.
- The library re-exports the contract annotations and the codecs;
  `package:flutter_lua_bridge/generated.dart` is removed.
- `LuaRuntime.bindLua` and `registerDart` no longer take a contract
  fingerprint. Versioning the shipped Lua against the Dart code is left to the
  application.
- Bundle official Lua 5.3.6, 5.4.9 and 5.5.0 under `third_party/`; select one
  with the `lua_version` or `lua_source` hook define (default 5.4).
- Replace the stack-oriented raw bindings with the `flb` C shim
  (`native/flb.h`): a stackless value/handle API whose interface is identical
  for every supported Lua release. **Breaking:** `raw.dart`, `LuaState` and the
  `lua_*`/`luaL_*` bindings are removed.
- `LuaRuntime` is the single Dart entry point: `run`/`eval`/`load`, globals,
  tables, functions, coroutines, userdata classes, modules, memory limit and
  interrupt, plus the support calls used by generated code.
- **Breaking:** `LuaRuntime.create()` opens `LuaLibrary.safe` by default
  (no `io`, `os`, `debug` or native module loading).
- **Breaking:** `LuaBridgeException.message` no longer embeds the traceback;
  read `traceback` and `status` instead.
- Host callbacks may re-enter the runtime; closing it inside a callback is
  still rejected.
- Migrate the Flutter basic demo and add a bidirectional BattleApi/HostApi example.
- Add generated Lua safety levels O1/O2/O3, result envelopes for O1/O2, Lua
  runtime type validators and `pcall` error capture.

## 0.0.1

- Initial release: raw Lua bindings and Flutter examples.
