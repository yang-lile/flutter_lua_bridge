# Performance compared with other engines

How `flutter_lua_bridge` compares with the other script engines an app
written in Dart or Flutter can embed. Use it to judge whether the speed of
the bridge matters for your case, not as the only reason to choose an
engine.

The numbers come from a separate benchmark project,
[`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks), which runs the same functions on every engine
and checks that each returns the same result before timing it. What the
bridge itself costs, measurement by measurement, is in
[`benchmarks/`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/benchmarks)
of this repository.

## The setup

- `flutter_lua_bridge` 0.5.0, with Lua
  5.4.9, on Flutter 3.50.1 (Dart 3.14.0). Release 0.4.1 takes about
  twice as long for the two workloads that only compute (7.0 ms for
  `fib(25)`, 8.1 ms for the loop): its interruption hook was always
  installed.
- A Flutter app built in release mode (AOT), on macOS 27.2 with an Apple
  silicon CPU, measured in the night to 16 December 2026.
- Every other engine is at the latest version that resolves on that Flutter
  release; a package that does not is left out.
- The whole set was measured in ten rounds, each in a new process. In a
  round, a workload runs for 1.5 seconds (at least 7 times) after a
  warm-up; each time below is the median of the medians of the rounds.
  A round started only when the machine was idle, and each at another
  engine. Single runs still vary: the
  [report with charts](https://yang-lile.github.io/script_engine_benchmarks/)
  shows the spread of the samples behind each number, and is updated with
  every new measurement.
- The app size is what the engine adds to the smallest macOS app that uses
  it, installed, in a release build that holds both arm64 and x86_64 code.
  A phone app holds one architecture, so expect about half.

## Results

Lower is better.

| Engine | Runs | Start-up | `fib(25)` | Loop, 1M | String, 10k parts | Sort 10k | Map, 10k | Dart calls script | Script calls Dart | App size |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Dart compiled with the app | the baseline | | 0.37 ms | 0.62 ms | 0.64 ms | 2.28 ms | 1.41 ms | 15 ns | 1 ns | |
| **[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge)** | Lua 5.4 in C, FFI | 32 µs | 2.9 ms | 4.5 ms | 1.57 ms | 2.45 ms | 2.66 ms | 243 ns | 234 ns | +0.80 MB |
| [`jsf`](https://pub.dev/packages/jsf) 1.2.1 | QuickJS, FFI | 412 µs | 4.5 ms | 11.9 ms | 0.79 ms | 3.42 ms | 1.71 ms | 3.1 µs | 2.6 µs | +2.37 MB |
| [`flutter_js`](https://pub.dev/packages/flutter_js) 0.8.7 | JavaScriptCore, FFI | 328 µs | 4.8 ms | 35.3 ms | 1.15 ms | 2.51 ms | 2.86 ms | 1.1 µs | 1.0 µs | +0.29 MB |
| [`fjs`](https://pub.dev/packages/fjs) 3.3.2 | QuickJS in Rust, FFI | 139 µs | 15.9 ms | 43.8 ms | 2.10 ms | 6.75 ms | 4.56 ms | 4.0 µs | asynchronous only | +16.5 MB |
| [`dart_eval`](https://pub.dev/packages/dart_eval) 1.0.2 | bytecode VM in Dart | 8.4 ms from source, 451 µs precompiled | 11.7 ms | 55.4 ms | 3.50 ms | 5.98 ms | 7.36 ms | 524 ns | 759 ns | +19.3 MB |
| [`lua_dardo_plus`](https://pub.dev/packages/lua_dardo_plus) 0.3.1 | Lua 5.3 VM in Dart | 83 µs | 131 ms | 192 ms | 4.35 ms | 14.1 ms | 6.88 ms | 407 ns | 516 ns | +1.10 MB |
| [`hetu_script`](https://pub.dev/packages/hetu_script) 0.8.0 | bytecode VM in Dart | 3.3 ms | 126 ms | 350 ms | 10.9 ms | 12.0 ms | 16.9 ms | 344 ns | 567 ns | +5.26 MB |
| [`js_interpreter`](https://pub.dev/packages/js_interpreter) 0.0.5 | JavaScript VM in Dart | 355 µs | 3.77 s | 221 ms | 22.4 ms | 1.84 s | 17.0 ms | 21 µs | 944 ns | +4.43 MB |
| [`d4rt`](https://pub.dev/packages/d4rt) 0.2.6 | tree-walking interpreter in Dart | 136 µs | 4.35 s | 616 ms | 40.8 ms | 42.9 ms | 14.8 ms | 4.9 µs | 1.7 µs | +10.8 MB |

[`flutter_js_runtime`](https://pub.dev/packages/flutter_js_runtime) 1.1.0
measures the same as `flutter_js`, and adds 0.20 MB.

Memory for one loaded engine, as growth of the resident set of a command
line program (approximate; not measured for the JavaScript plugins):
`flutter_lua_bridge` 64 KB, `lua_dardo_plus` 148 KB, `d4rt` 250 KB,
`js_interpreter` 887 KB, `dart_eval` 1.1 to 2.1 MB, `hetu_script` 2.2 MB.

## What the numbers say

- **Crossing between Dart and the script is where the bridge leads**: a
  call in either direction costs about a quarter of a microsecond, 4 to 16
  times less than the JavaScript engines that run through FFI. Code that
  calls across often (UI callbacks, game rules, formulas) gains the most.
- **Start-up is the fastest measured**, 32 microseconds for a runtime with
  the script loaded, so a runtime per screen or per task is affordable.
- **Inside the script, the C engines are in one group**. Lua is the fastest
  on recursive calls and on the integer loop and ties on sorting; QuickJS
  takes half the time to build a string and about a third less for the hash
  map. The integer loop is also where the bridge varies the most, from 3.6
  to 6.0 ms between single runs, where the other engines stay within a few
  percent; its slowest run is still faster than the next engine.
- **Engines written in Dart are slower on work inside the script**, from 2
  to 12 times (`dart_eval`) to more than a thousand times. They need no
  native code, which matters where native code cannot ship.
- **Size**: the bridge adds 0.8 MB with both architectures, the Lua VM
  included. Only the packages that use the JavaScriptCore of the system add
  less; a compiler or interpreter written in Dart adds 4 to 19 MB.
- `interrupt()`, `timeLimit` and a `LuaWorker` timeout cost nothing in these
  numbers: the bridge installs its hook when one of them fires (see
  [Runtime API](runtime-api.md#limits-and-the-sandbox)).

## Limits of this comparison

- One desktop machine. The order of the engines carries over to a phone;
  the absolute times do not. Run the benchmark app on the device you ship
  to.
- JavaScriptCore was measured on macOS only. Do not carry its numbers over
  to iOS without measuring there.
- Windows is not measured. There the bridge still polls for interruptions,
  and Lua code runs at about the speed of release 0.4.1.
- These are micro-benchmarks: a call, a loop, a table. An app that mostly
  waits for the network or draws will not notice the difference between
  the faster engines.
- Speed is one criterion. The language your team writes, typed contracts,
  the sandbox and limits for scripts you did not write, the size added to
  the app and the store rules (see [Store compliance](store-compliance.md))
  weigh as much.
