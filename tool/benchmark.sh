#!/bin/sh
# Runs the benchmarks in benchmarks/ and compares them with the baseline.
#
#   ./tool/benchmark.sh            # print the numbers next to the baseline
#   ./tool/benchmark.sh --check    # also fail when one is 1.5x slower
#   ./tool/benchmark.sh --update   # replace the baseline with this run
#
# BENCH_TOLERANCE changes the 1.5. FLUTTER_CMD chooses the flutter command,
# for example FLUTTER_CMD="fvm flutter".
set -eu

case "${1:-}" in
  "") ;;
  --check) export BENCH_CHECK=1 ;;
  --update) export BENCH_UPDATE=1 ;;
  *) echo "usage: $0 [--check | --update]" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/../benchmarks"
# One file at a time: files run in parallel otherwise, and take each
# other's CPU.
for file in benchmark/*_benchmark.dart; do
  ${FLUTTER_CMD:-flutter} test --reporter=expanded "$file"
done
