// The home page and the chapters that are Dart pages. Chapters 6 and 7 are
// in ui_gallery_test.dart, the game and the script errors in test/game.
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge_example/chapters/canvas_page.dart';
import 'package:flutter_lua_bridge_example/chapters/worker_page.dart';
import 'package:flutter_lua_bridge_example/l10n/app_localizations.dart';
import 'package:flutter_lua_bridge_example/l10n/delegates.dart';
import 'package:flutter_lua_bridge_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> start(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1200, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// A page with a LuaWorker: isolates answer in real time, so wait for
  /// [finder] with real pauses between the frames.
  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 500 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets);
  }

  Widget page(Widget child) => MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  testWidgets('the home page lists the chapters in both languages', (
    tester,
  ) async {
    await start(tester);
    expect(find.text('flutter_lua_bridge 分步示例'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(9));
    expect(find.text('运行 Lua，读取结果'), findsOneWidget);
    expect(find.text('完整应用：抽卡战斗游戏'), findsOneWidget);

    await tester.tap(find.byTooltip('切换语言'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(find.text('Run Lua and read the results'), findsOneWidget);
  });

  testWidgets('chapter 1 reads the globals of a Lua file', (tester) async {
    await start(tester);
    await tap(tester, '运行 Lua，读取结果');
    await tap(tester, '运行');
    for (final line in [
      'shop_name = Lua 小店',
      'page_size = 12',
      'tags = [新品, 折扣, 包邮]',
      // A Lua table has no key order.
      'free_above: 99',
      'regions: [华东, 华南]',
      'name_bytes = 10, name_characters = 6',
      'moving_average(prices, 3) = [12.0, 13.0, 14.0, 15.333333333333334]',
      'order_record(7, 99.5) = 12 bytes: id 7, total 99.5',
      'printed = (config loaded | Lua 小店 | 12)',
      'a syntax error in draft.lua is at draft.lua:2',
      'greeting("Ada", 1) = 你好，Ada，欢迎来到 Lua 小店',
      'greeting("Ada", 3) = 欢迎回来，Ada！这是第 3 次光临 Lua 小店',
    ]) {
      expect(find.textContaining(line), findsOneWidget, reason: line);
    }
    // The source of the Lua file is on the page.
    await tap(tester, 'Lua 源码: config.lua');
    expect(find.textContaining('page_size = 3 * 4'), findsOneWidget);
  });

  testWidgets('chapter 2: Lua waits for an asynchronous Dart function', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'Lua 调用 Dart 函数');

    await tester.tap(find.text('fetch_user(3)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Lua is waiting; the page keeps drawing.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('User 3（3 级会员）\n余额：¥370.35\n可用优惠：¥37.03'), findsOneWidget);

    // The future fails: an error at the Lua call.
    await tester.tap(find.text('fetch_user(404)'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('user 404 not found'), findsOneWidget);
  });

  testWidgets('chapter 3: every implementation of the contract', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, '类型安全的契约');

    await tester.tap(find.byTooltip('运行'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lua version = '), findsOneWidget);

    await tap(tester, '运行');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    for (final line in [
      'PureLuaApi.calculate → 23 (pure-lua)',
      'PureTealApi.calculate → 23 (pure-teal)',
      'DynamicLuaApi.calculate → 23 (dynamic:affine)',
      'DartHostLuaApi.calculate → 23 (host:dart-host)',
      'DartHostLuaApi.calculateWithBonus → 29 (host:dart-host)',
    ]) {
      expect(find.textContaining(line), findsOneWidget, reason: line);
    }

    // The asynchronous Dart function fails: the call throws, with the
    // status and the message of the failure.
    await tap(tester, 'offline');
    await tap(tester, '运行');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('calculateWithBonus → LuaBridgeException (host)'),
      findsOneWidget,
    );
    expect(find.textContaining('no connection'), findsOneWidget);
  });

  testWidgets('chapter 5: a LuaWorker computes, and a timeout stops a loop', (
    tester,
  ) async {
    // The chapter 3 test loaded dynamic_lua.lua: its cached future belongs to
    // the fake clock of that test and would never answer here.
    rootBundle.clear();
    // Tall enough for every card of the page.
    tester.view
      ..physicalSize = const Size(1200, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(const WorkerPage(limit: 2000)));
    await tester.pump();

    // 303 primes below 2000.
    await tester.tap(find.textContaining('LuaWorker：'));
    await until(tester, find.textContaining('count_primes(2000) = 303'));
    expect(find.textContaining('界面卡住 '), findsOneWidget);

    await tester.tap(find.text('死循环，500 毫秒超时'));
    await until(tester, find.textContaining('forever() = interrupted'));

    // The worker is still usable after the timeout.
    await tester.tap(find.textContaining('LuaWorker：'));
    await tester.pump();
    expect(find.textContaining('count_primes(2000) = 303'), findsNothing);
    await until(tester, find.textContaining('count_primes(2000) = 303'));

    // A generated client in a worker: a typed result on this isolate.
    await tester.tap(find.textContaining('类型化契约放进 worker'));
    await until(tester, find.textContaining('= 23 (dynamic:affine)'));

    // Without an isolate the call gives the same result.
    await tester.tap(find.textContaining('不开 isolate：'));
    await until(
      tester,
      find.descendant(
        of: find.byType(Card).first,
        matching: find.textContaining('count_primes(2000) = 303'),
      ),
    );
    expect(find.textContaining('count_primes(2000) = 303'), findsNWidgets(2));

    // Nor does an endless loop freeze the app for good: the time limit of
    // the runtime stops it on the UI isolate.
    await tester.tap(find.textContaining('界面线程上的死循环'));
    await until(
      tester,
      find.textContaining('forever() = interrupted: timed out after'),
    );
  });

  testWidgets('chapter 8: Lua display lists are painted frame by frame', (
    tester,
  ) async {
    await tester.pumpWidget(page(const CanvasPage()));
    await until(tester, find.textContaining('帧数：3'));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is CustomPaint &&
                        widget.painter is DisplayListPainter,
                  ),
                )
                .painter!
            as DisplayListPainter;
    // Six orbits and planets, two hands, the hub and the caption.
    expect(painter.ops, hasLength(16));
    expect(painter.ops.last, containsPair('op', 'text'));

    // Paused, no more frames arrive.
    await tester.tap(find.byTooltip('暂停'));
    await tester.pump();
    final shown = tester
        .widget<SelectableText>(
          find.byWidgetPredicate(
            (widget) =>
                widget is SelectableText && widget.data!.startsWith('帧数：'),
          ),
        )
        .data;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(shown!), findsOneWidget);
  });
}
