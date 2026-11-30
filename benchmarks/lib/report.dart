// Collects the measurements of a benchmark file and compares them with the
// baseline.
import 'dart:convert';
import 'dart:io';

/// The time of [body] in microseconds: the smallest of [rounds] runs, after
/// [warmup] runs that are not measured.
///
/// The smallest run is the closest to the cost without a garbage collection
/// or another process taking the CPU; a mean spreads those over every run.
double measure(void Function() body, {int rounds = 100, int warmup = 50}) {
  for (var i = 0; i < warmup; i++) {
    body();
  }
  var best = double.infinity;
  final watch = Stopwatch();
  for (var i = 0; i < rounds; i++) {
    watch
      ..reset()
      ..start();
    body();
    watch.stop();
    if (watch.elapsedMicroseconds < best) {
      best = watch.elapsedMicroseconds.toDouble();
    }
  }
  return best;
}

/// As [measure], for a [body] that returns a Future.
Future<double> measureAsync(
  Future<void> Function() body, {
  int rounds = 100,
  int warmup = 50,
}) async {
  for (var i = 0; i < warmup; i++) {
    await body();
  }
  var best = double.infinity;
  final watch = Stopwatch();
  for (var i = 0; i < rounds; i++) {
    watch
      ..reset()
      ..start();
    await body();
    watch.stop();
    if (watch.elapsedMicroseconds < best) {
      best = watch.elapsedMicroseconds.toDouble();
    }
  }
  return best;
}

/// The measurements of one benchmark file, in microseconds.
///
/// [finish] prints them next to `baseline/<name>.json` and writes them to
/// `build/<name>.json`. The environment decides what a difference means:
///
/// - `BENCH_UPDATE=1` replaces the baseline with this run;
/// - `BENCH_CHECK=1` fails when a measurement is more than `BENCH_TOLERANCE`
///   (default 1.5) times its baseline.
class Report {
  Report(this.name);

  final String name;
  final _values = <String, double>{};

  void add(String metric, double microseconds) {
    _values[metric] = double.parse(microseconds.toStringAsFixed(2));
  }

  /// The metrics slower than the tolerance allows; empty unless
  /// `BENCH_CHECK=1`.
  List<String> finish() {
    final env = Platform.environment;
    final baselineFile = File('baseline/$name.json');
    final baseline = baselineFile.existsSync()
        ? (jsonDecode(baselineFile.readAsStringSync()) as Map)
              .cast<String, num>()
        : const <String, num>{};
    final tolerance = double.parse(env['BENCH_TOLERANCE'] ?? '1.5');
    final slower = <String>[];

    final width = _values.keys.fold(6, (w, k) => k.length > w ? k.length : w);
    stdout.writeln('');
    stdout.writeln(
      '${'metric'.padRight(width)}  ${'now'.padLeft(12)}  '
      '${'baseline'.padLeft(12)}  ratio',
    );
    for (final MapEntry(key: metric, value: now) in _values.entries) {
      final before = baseline[metric];
      final ratio = before == null || before == 0 ? null : now / before;
      if (ratio != null && ratio > tolerance) slower.add(metric);
      stdout.writeln(
        '${metric.padRight(width)}  ${_format(now).padLeft(12)}  '
        '${(before == null ? '-' : _format(before.toDouble())).padLeft(12)}  '
        '${ratio == null ? '-' : '${ratio.toStringAsFixed(2)}x'}'
        '${ratio != null && ratio > tolerance ? '  SLOWER' : ''}',
      );
    }

    const encoder = JsonEncoder.withIndent('  ');
    Directory('build').createSync(recursive: true);
    File('build/$name.json').writeAsStringSync('${encoder.convert(_values)}\n');
    if (env['BENCH_UPDATE'] == '1') {
      baselineFile.parent.createSync(recursive: true);
      baselineFile.writeAsStringSync('${encoder.convert(_values)}\n');
      stdout.writeln('baseline/$name.json updated');
      return const [];
    }
    return env['BENCH_CHECK'] == '1' ? slower : const [];
  }

  static String _format(double microseconds) => microseconds >= 1000
      ? '${(microseconds / 1000).toStringAsFixed(2)} ms'
      : '${microseconds.toStringAsFixed(2)} µs';
}
