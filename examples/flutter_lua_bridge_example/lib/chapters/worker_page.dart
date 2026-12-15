// Chapter 5: Lua work on a background isolate with LuaWorker, next to the
// same work as a synchronous call. typed_worker.dart puts a generated client
// in a worker.
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../bridge/scenarios.dart';
import '../l10n/app_localizations.dart';
import 'chapter_page.dart';
import 'typed_worker.dart';

const _asset = 'assets/lua/chapters/worker.lua';
const _contractAsset = 'assets/lua/dynamic_lua.lua';

/// How far `count_primes` counts: about a second. A shorter freeze is
/// measured but hard to see.
const primeLimit = 1500000;

/// What a run gave: its value or error, how long it took, and the longest
/// time the UI went without drawing a frame meanwhile.
typedef _Outcome = ({String text, bool failed, int milliseconds, int pause});

class WorkerPage extends StatefulWidget {
  const WorkerPage({super.key, this.limit = primeLimit});

  /// The argument of `count_primes`; tests use a smaller one.
  final int limit;

  @override
  State<WorkerPage> createState() => _WorkerPageState();
}

class _WorkerPageState extends State<WorkerPage>
    with SingleTickerProviderStateMixin {
  late final Future<String> _source = rootBundle.loadString(_asset);

  /// Started once and reused: a worker is an isolate with a runtime, so
  /// keep one for many calls rather than one per call.
  late final Future<LuaWorker> _worker = _startWorker();

  /// A generated client in a worker of its own, started at its first use.
  Future<CalculatorWorker>? _calculator;

  /// Ticks once per frame, to measure the pauses between frames.
  late final Ticker _frames = createTicker(_frame);
  final _sinceFrame = Stopwatch()..start();
  int _longestPause = 0;

  /// The time between the latest frames, drawn as bars.
  final _gaps = FrameGaps();

  int? _running;
  final _outcomes = <int, _Outcome>{};

  @override
  void initState() {
    super.initState();
    _frames.start();
  }

  Future<LuaWorker> _startWorker() async {
    final worker = await LuaWorker.spawn(debugName: 'chapter 5');
    // Defines the functions in the worker's runtime.
    await worker.run(await _source, name: '@$_asset');
    return worker;
  }

  void _frame(Duration _) {
    final pause = _sinceFrame.elapsedMilliseconds;
    if (pause > _longestPause) _longestPause = pause;
    _sinceFrame.reset();
    _gaps.add(pause);
  }

  @override
  void dispose() {
    _frames.dispose();
    _gaps.dispose();
    // Closing stops a call that is still running.
    _worker.then((worker) => worker.close()).ignore();
    _calculator?.then((calculator) => calculator.close()).ignore();
    super.dispose();
  }

  Future<void> _measure(int index, Future<Object?> Function() work) async {
    setState(() {
      _running = index;
      _outcomes.remove(index);
    });
    // A frame with the button disabled, then measure from there.
    await SchedulerBinding.instance.endOfFrame;
    _longestPause = 0;
    _sinceFrame.reset();
    final watch = Stopwatch()..start();
    String text;
    var failed = false;
    try {
      text = '${await work()}';
    } on LuaBridgeException catch (e) {
      text = '${e.status.name}: ${e.message}';
      failed = true;
    } on StateError {
      return; // The page closed the worker while the call ran.
    }
    final milliseconds = watch.elapsedMilliseconds;
    if (!mounted) return;
    // The frame after the work ends a pause too.
    setState(() {});
    await SchedulerBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() {
      _running = null;
      _outcomes[index] = (
        text: text,
        failed: failed,
        milliseconds: milliseconds,
        pause: _longestPause,
      );
    });
  }

  /// No isolate: the call runs on the UI thread, and nothing else runs
  /// until Lua returns, not even the spinner.
  Future<Object?> _onUiIsolate() async {
    final lua = LuaRuntime.create();
    try {
      lua.run(await _source);
      return (lua['count_primes'] as LuaFunction).call([widget.limit]).single;
    } finally {
      lua.close();
    }
  }

  /// The same call in the worker: this isolate only waits for the answer.
  Future<Object?> _inWorker() async =>
      (await (await _worker).call('count_primes', [widget.limit])).single;

  /// An endless loop, stopped by the timeout. The worker stays usable.
  Future<Object?> _forever() async => (await _worker).call(
    'forever',
    const [],
    timeout: const Duration(milliseconds: 500),
  );

  /// No isolate, and a script that never returns: the time limit of the
  /// runtime stops it, so the UI stalls for that long and not for good.
  Future<Object?> _foreverOnUi() async {
    final lua = LuaRuntime.create(timeLimit: const Duration(milliseconds: 200));
    try {
      lua.run(await _source);
      return (lua['forever'] as LuaFunction).call().single;
    } finally {
      lua.close();
    }
  }

  /// A typed call: the contract is checked in the worker, and this isolate
  /// gets a [CalculationResult] or a [LuaBridgeException].
  Future<Object?> _typed() async {
    final calculator = await (_calculator ??= rootBundle
        .loadString(_contractAsset)
        .then(CalculatorWorker.spawn));
    final result = await calculator.calculate(
      const CalculationInput(
        base: 7,
        multiplier: 3,
        add: 2,
        operation: 'affine',
      ),
    );
    return '${result.value} (${result.implementation})';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final runs = [
      (l10n.chapter5OnUi, 'count_primes(${widget.limit})', _onUiIsolate),
      (l10n.chapter5OnWorker, 'count_primes(${widget.limit})', _inWorker),
      (l10n.chapter5Forever, 'forever()', _forever),
      (l10n.chapter5Typed, 'DynamicLuaApi.calculate(affine)', _typed),
      (l10n.chapter5ForeverOnUi, 'forever()', _foreverOnUi),
    ];
    return ChapterPage(
      title: l10n.chapter5Title,
      intro: l10n.chapter5Intro,
      luaAssets: const [_asset, _contractAsset],
      children: [
        const Center(
          child: SizedBox.square(
            dimension: 48,
            child: CircularProgressIndicator(),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: CustomPaint(painter: _FrameGapsPainter(_gaps)),
        ),
        Center(child: Text(l10n.chapter5Spinner)),
        const SizedBox(height: 16),
        for (final (index, (label, call, work)) in runs.indexed)
          Card(
            // The run in progress stands out.
            color: _running == index
                ? Theme.of(context).colorScheme.primaryContainer
                : null,
            child: ListTile(
              title: Text(label),
              subtitle: switch (_outcomes[index]) {
                _ when _running == index => Text(
                  '$call\n${l10n.chapter5Running}',
                ),
                null => Text(call),
                final outcome => Text(
                  '$call = ${outcome.text}\n'
                  '${outcome.milliseconds} ms · '
                  '${l10n.chapter5Stall(outcome.pause)}',
                  style: TextStyle(color: outcome.failed ? Colors.red : null),
                ),
              },
              isThreeLine: _running == index || _outcomes[index] != null,
              trailing: Icon(
                _running == index ? Icons.hourglass_top : Icons.play_arrow,
              ),
              enabled: _running == null || _running == index,
              onTap: _running == null ? () => _measure(index, work) : null,
            ),
          ),
      ],
    );
  }
}

/// The time between the latest frames, in milliseconds, oldest first.
class FrameGaps extends ChangeNotifier {
  static const _kept = 180;
  final values = <int>[];

  void add(int milliseconds) {
    values.add(milliseconds);
    if (values.length > _kept) values.removeAt(0);
    notifyListeners();
  }
}

/// One bar per frame: its height is the time since the frame before, and a
/// frame that came late is red.
class _FrameGapsPainter extends CustomPainter {
  _FrameGapsPainter(this.gaps) : super(repaint: gaps);

  final FrameGaps gaps;

  /// A bar this long fills the height.
  static const _full = 1000;

  /// A frame later than this was a freeze the user can see.
  static const _late = 50;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / FrameGaps._kept;
    final paint = Paint();
    for (final (i, gap) in gaps.values.indexed) {
      final height = (gap / _full).clamp(0.04, 1.0) * size.height;
      paint.color = gap > _late ? Colors.red : Colors.green;
      canvas.drawRect(
        Rect.fromLTWH(i * width, size.height - height, width, height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_FrameGapsPainter old) => old.gaps != gaps;
}
