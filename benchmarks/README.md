# Benchmarks

What the framework costs, as numbers that a change can be compared against.

These numbers compare the framework only with itself: they are taken in debug
mode and are not for quoting. For a comparison with other script engines, in
release mode, see
[`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks)
and its [report with charts](https://yang-lile.github.io/script_engine_benchmarks/).

```sh
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh            # numbers next to the baseline
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh --check    # fail when one is 1.5x slower
FLUTTER_CMD="fvm flutter" ./tool/benchmark.sh --update   # replace the baseline
```

| File | What it measures |
| --- | --- |
| `benchmark/core_benchmark.dart` | `flutter_lua_bridge`: starting a runtime, a loop with and without a time limit, a call in each direction, copying tables, arrays of numbers and strings across, waiting for a `Future`, and a `LuaWorker` |
| `benchmark/ui_benchmark.dart` | `flutter_lua_bridge_ui`: one interaction in a list of 50, 200 and 1000 items, split into the Lua part, the call and the frame |

Each number is the smallest of many runs, in microseconds: the smallest run
is the closest to the cost without a garbage collection or another process
taking the CPU. `baseline/*.json` holds the numbers of the machine that last
ran `--update`, and `build/*.json` those of the latest run.

## Reading the numbers

- The benchmarks run with `flutter test`: Dart in debug mode (JIT), Lua as
  the compiled native library, and frames painted without a GPU. Compare a
  number with its baseline and with the other numbers, not with a frame
  budget. For the time of a real frame, run the example app in profile mode.
- A baseline belongs to one machine. Run `--update` on yours before a
  change, and `--check` after it.
- The tolerance is 1.5 because the timings of a shared machine move by tens
  of percent; set `BENCH_TOLERANCE` to change it.

## Adding a measurement

Add `report.add('group.name', measure(() { ... }))` to a file in
`benchmark/`, or add a file named `*_benchmark.dart` with its own
`Report('<name>')`, then run `--update`. `lib/report.dart` has `measure`,
`measureAsync` and `Report`.
