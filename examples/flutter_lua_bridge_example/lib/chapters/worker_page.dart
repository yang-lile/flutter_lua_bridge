// Chapter 5: Lua work on a background isolate with LuaWorker.
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'chapter_page.dart';

const _asset = 'assets/lua/chapters/worker.lua';

/// How far `count_primes` counts: long enough to see the UI freeze.
const primeLimit = 600000;

class WorkerPage extends StatefulWidget {
  const WorkerPage({super.key, this.limit = primeLimit});

  /// The argument of `count_primes`; tests use a smaller one.
  final int limit;

  @override
  State<WorkerPage> createState() => _WorkerPageState();
}

class _WorkerPageState extends State<WorkerPage> {
  late final Future<String> _source = rootBundle.loadString(_asset);

  /// Started once and reused: a worker is an isolate with a runtime, so
  /// keep one for many calls rather than one per call.
  late final Future<LuaWorker> _worker = _startWorker();
  bool _busy = false;
  String? _result;
  bool _failed = false;

  Future<LuaWorker> _startWorker() async {
    final worker = await LuaWorker.spawn(debugName: 'chapter 5');
    // Defines the functions in the worker's runtime.
    await worker.run(await _source, name: '@$_asset');
    return worker;
  }

  @override
  void dispose() {
    // Closing stops a call that is still running.
    _worker.then((worker) => worker.close()).ignore();
    super.dispose();
  }

  Future<void> _measure(Future<Object?> Function() work) async {
    setState(() {
      _busy = true;
      _result = null;
    });
    final watch = Stopwatch()..start();
    try {
      final value = await work();
      _show('$value (${watch.elapsedMilliseconds} ms)', failed: false);
    } on LuaBridgeException catch (e) {
      _show(
        '${e.status.name}: ${e.message} '
        '(${watch.elapsedMilliseconds} ms)',
        failed: true,
      );
    } on StateError {
      // The page closed the worker while the call ran.
    }
  }

  void _show(String text, {required bool failed}) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = text;
      _failed = failed;
    });
  }

  /// On this isolate: nothing else runs until Lua returns, not even the
  /// spinner.
  Future<Object?> _onUiIsolate() async {
    final source = await _source;
    // Lets the spinner show before the UI freezes.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final lua = LuaRuntime.create();
    try {
      lua.run(source);
      return (lua['count_primes'] as LuaFunction).call([widget.limit]).single;
    } finally {
      lua.close();
    }
  }

  Future<Object?> _inWorker() async =>
      (await (await _worker).call('count_primes', [widget.limit])).single;

  /// An endless loop, stopped by the timeout. The worker stays usable.
  Future<Object?> _forever() async => (await _worker).call(
    'forever',
    const [],
    timeout: const Duration(milliseconds: 500),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ChapterPage(
      title: l10n.chapter5Title,
      intro: l10n.chapter5Intro,
      luaAssets: const [_asset],
      children: [
        const Center(
          child: SizedBox.square(
            dimension: 48,
            child: CircularProgressIndicator(),
          ),
        ),
        const SizedBox(height: 16),
        for (final (label, work) in [
          (l10n.chapter5OnUi, _onUiIsolate),
          (l10n.chapter5OnWorker, _inWorker),
          (l10n.chapter5Forever, _forever),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonal(
              onPressed: _busy ? null : () => _measure(work),
              child: Text(label),
            ),
          ),
        if (_result case final result?) ResultText(result, error: _failed),
      ],
    );
  }
}
