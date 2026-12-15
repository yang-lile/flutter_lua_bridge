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
  silicon CPU, measured on 15 December 2026.
- Every other engine is at the latest version that resolves on that Flutter
  release; a package that does not is left out.
- The whole set was measured in ten rounds, each in a new process. In a
  round, a workload runs for 1.5 seconds (at least 7 times) after a
  warm-up; each time below is the median of the medians of the rounds.
  Timings vary from run to run on a machine in normal use: the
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
| Dart compiled with the app | the baseline | | 0.40 ms | 0.65 ms | 0.65 ms | 2.31 ms | 1.52 ms | 16 ns | 1 ns | |
| **[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge)** | Lua 5.4 in C, FFI | 35 µs | 3.4 ms | 5.3 ms | 1.74 ms | 2.69 ms | 3.02 ms | 293 ns | 302 ns | +0.80 MB |
| [`jsf`](https://pub.dev/packages/jsf) 1.2.1 | QuickJS, FFI | 464 µs | 5.6 ms | 13.8 ms | 0.97 ms | 4.12 ms | 1.90 ms | 3.7 µs | 2.8 µs | +2.37 MB |
| [`flutter_js`](https://pub.dev/packages/flutter_js) 0.8.7 | JavaScriptCore, FFI | 344 µs | 5.2 ms | 36.3 ms | 1.19 ms | 2.57 ms | 2.99 ms | 1.1 µs | 1.0 µs | +0.29 MB |
| [`fjs`](https://pub.dev/packages/fjs) 3.3.2 | QuickJS in Rust, FFI | 157 µs | 17.4 ms | 45.9 ms | 2.24 ms | 7.46 ms | 4.72 ms | 4.2 µs | asynchronous only | +16.5 MB |
| [`dart_eval`](https://pub.dev/packages/dart_eval) 1.0.2 | bytecode VM in Dart | 8.9 ms from source, 489 µs precompiled | 12.9 ms | 64.3 ms | 3.82 ms | 6.75 ms | 8.55 ms | 579 ns | 833 ns | +19.3 MB |
| [`lua_dardo_plus`](https://pub.dev/packages/lua_dardo_plus) 0.3.1 | Lua 5.3 VM in Dart | 94 µs | 143 ms | 219 ms | 4.70 ms | 15.4 ms | 7.40 ms | 442 ns | 540 ns | +1.10 MB |
| [`hetu_script`](https://pub.dev/packages/hetu_script) 0.8.0 | bytecode VM in Dart | 4.1 ms | 140 ms | 391 ms | 12.3 ms | 13.1 ms | 19.9 ms | 388 ns | 638 ns | +5.26 MB |
| [`js_interpreter`](https://pub.dev/packages/js_interpreter) 0.0.5 | JavaScript VM in Dart | 415 µs | 4.18 s | 236 ms | 24.9 ms | 1.97 s | 18.4 ms | 22 µs | 1.0 µs | +4.43 MB |
| [`d4rt`](https://pub.dev/packages/d4rt) 0.2.6 | tree-walking interpreter in Dart | 156 µs | 4.99 s | 683 ms | 49.6 ms | 51.2 ms | 17.2 ms | 5.8 µs | 2.0 µs | +10.8 MB |

[`flutter_js_runtime`](https://pub.dev/packages/flutter_js_runtime) 1.1.0
measures the same as `flutter_js`, and adds 0.20 MB.

Memory for one loaded engine, as growth of the resident set of a command
line program (approximate; not measured for the JavaScript plugins):
`flutter_lua_bridge` 65 KB, `lua_dardo_plus` 149 KB, `d4rt` 250 KB,
`js_interpreter` 886 KB, `dart_eval` 1.1 to 2.1 MB, `hetu_script` 2.2 MB.

## What the numbers say

- **Crossing between Dart and the script is where the bridge leads**: a
  call in either direction costs about 0.3 microseconds, 3 to 15 times less
  than the JavaScript engines that run through FFI. Code that calls across often (UI
  callbacks, game rules, formulas) gains the most.
- **Start-up is the fastest measured**, 35 microseconds for a runtime with
  the script loaded, so a runtime per screen or per task is affordable.
- **Inside the script, the C engines are in one group**. Lua is the fastest
  on recursive calls and on the integer loop and ties on sorting; QuickJS
  takes about 45% less time to build a string and 40% less for the hash
  map.
- **Engines written in Dart are slower on work inside the script**, from 2
  to 13 times (`dart_eval`) to more than a thousand times. They need no native code,
  which matters where native code cannot ship.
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
