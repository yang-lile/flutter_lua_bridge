// Chapter 8: Lua returns a display list for each frame, Dart paints it.
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'chapter_page.dart';

const _asset = 'assets/lua/chapters/canvas.lua';
const _canvasHeight = 320.0;

class CanvasPage extends StatefulWidget {
  const CanvasPage({super.key});

  @override
  State<CanvasPage> createState() => _CanvasPageState();
}

class _CanvasPageState extends State<CanvasPage> {
  late final Future<LuaWorker> _worker = _startWorker();
  final _clock = Stopwatch()..start();
  bool _running = true;
  Size _size = const Size(360, _canvasHeight);

  /// The last display list, and how long Lua took for it.
  List<Object?> _ops = const [];
  int _luaMicroseconds = 0;
  int _frames = 0;

  /// The language of the text Lua draws.
  String _language = 'zh';
  String? _error;

  /// Counts the loops started, so that a loop paused and resumed while its
  /// call ran ends instead of running next to the new one.
  int _loops = 0;

  Future<LuaWorker> _startWorker() async {
    final worker = await LuaWorker.spawn(debugName: 'chapter 8');
    await worker.run(await rootBundle.loadString(_asset), name: '@$_asset');
    return worker;
  }

  @override
  void initState() {
    super.initState();
    _loop();
  }

  @override
  void dispose() {
    _running = false;
    _worker.then((worker) => worker.close()).ignore();
    super.dispose();
  }

  /// One `draw` call per frame, the next one once the frame is shown.
  Future<void> _loop() async {
    final loop = ++_loops;
    final worker = await _worker;
    bool current() => mounted && _running && loop == _loops;
    while (current()) {
      final watch = Stopwatch()..start();
      final t = _clock.elapsedMicroseconds / 1e6;
      final List<Object?> ops;
      try {
        ops =
            (await worker.call('draw', [
                  t,
                  _size.width,
                  _size.height,
                  _language,
                ])).single
                as List<Object?>;
      } on StateError {
        return; // The page closed the worker.
      } on LuaBridgeException catch (e) {
        if (mounted) setState(() => _error = e.message);
        return;
      }
      if (!current()) return;
      setState(() {
        _ops = ops;
        _luaMicroseconds = watch.elapsedMicroseconds;
        _frames++;
      });
      await SchedulerBinding.instance.endOfFrame;
    }
  }

  void _toggle() {
    setState(() => _running = !_running);
    if (_running) {
      _clock.start();
      _loop();
    } else {
      _clock.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    _language = l10n.localeName;
    return ChapterPage(
      title: l10n.chapter8Title,
      intro: l10n.chapter8Intro,
      luaAssets: const [_asset],
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            _size = Size(constraints.maxWidth, _canvasHeight);
            return SizedBox(
              height: _canvasHeight,
              child: CustomPaint(
                size: _size,
                painter: DisplayListPainter(_ops),
              ),
            );
          },
        ),
        if (_error case final error?) ResultText(error, error: true),
        Row(
          children: [
            Expanded(
              child: ResultText(
                l10n.canvasStatus(
                  _frames,
                  (_luaMicroseconds / 1000).toStringAsFixed(1),
                ),
              ),
            ),
            IconButton(
              tooltip: _running ? l10n.pause : l10n.resume,
              onPressed: _toggle,
              icon: Icon(_running ? Icons.pause : Icons.play_arrow),
            ),
          ],
        ),
      ],
    );
  }
}

/// Paints the display list of `lua/src/chapters/canvas.lua`.
class DisplayListPainter extends CustomPainter {
  DisplayListPainter(this.ops);

  final List<Object?> ops;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xFF101418), BlendMode.src);
    for (final op in ops) {
      if (op is! Map) continue;
      double number(String key) => (op[key] as num? ?? 0).toDouble();
      final paint = Paint()..color = Color(op['color'] as int? ?? 0xFFFFFFFF);
      switch (op['op']) {
        case 'circle':
          if (op['stroke'] != null) {
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = number('stroke');
          }
          canvas.drawCircle(
            Offset(number('x'), number('y')),
            number('r'),
            paint,
          );
        case 'line':
          paint
            ..strokeWidth = number('width')
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(number('x1'), number('y1')),
            Offset(number('x2'), number('y2')),
            paint,
          );
        case 'text':
          TextPainter(
              text: TextSpan(
                text: '${op['text']}',
                style: TextStyle(color: paint.color, fontSize: number('size')),
              ),
              textDirection: TextDirection.ltr,
            )
            ..layout()
            ..paint(canvas, Offset(number('x'), number('y')));
      }
    }
  }

  @override
  bool shouldRepaint(DisplayListPainter oldDelegate) => oldDelegate.ops != ops;
}
