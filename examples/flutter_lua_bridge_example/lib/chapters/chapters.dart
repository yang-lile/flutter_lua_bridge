import 'package:material_ui/material_ui.dart';

import '../game/game_demo_page.dart';
import '../game/script_errors_page.dart';
import '../l10n/app_localizations.dart';
import 'canvas_page.dart';
import 'contracts_page.dart';
import 'dart_functions_page.dart';
import 'run_lua_page.dart';
import 'worker_page.dart';

/// One step of the example: what it is about, the files to read, and the
/// page or the named route that shows it.
class Chapter {
  const Chapter({
    required this.title,
    required this.summary,
    required this.files,
    this.page,
    this.route,
  });

  final String Function(AppLocalizations) title;
  final String Function(AppLocalizations) summary;
  final List<String> files;
  final WidgetBuilder? page;

  /// A route of `galleryRoute`, for chapters that run Lua screens.
  final String? route;
}

/// The chapters in reading order. Each one uses what the previous ones
/// showed and adds one ability.
final chapters = <Chapter>[
  Chapter(
    title: (l) => l.chapter1Title,
    summary: (l) => l.chapter1Summary,
    files: const [
      'lib/chapters/run_lua_page.dart',
      'lua/src/chapters/config.lua',
    ],
    page: (_) => const RunLuaPage(),
  ),
  Chapter(
    title: (l) => l.chapter2Title,
    summary: (l) => l.chapter2Summary,
    files: const [
      'lib/chapters/dart_functions_page.dart',
      'lua/src/chapters/host_functions.lua',
    ],
    page: (_) => const DartFunctionsPage(),
  ),
  Chapter(
    title: (l) => l.chapter3Title,
    summary: (l) => l.chapter3Summary,
    files: const [
      'lib/bridge/scenarios.dart',
      'lib/bridge/scenario_host.dart',
      'lib/chapters/contracts_page.dart',
      'lua/src/pure_lua.lua',
      'lua/src/pure_teal.tl',
      'lua/src/dynamic_lua.lua',
      'lua/src/dart_host.lua',
      'lua/test/dart_host_test.lua',
    ],
    page: (_) => const ContractsPage(),
  ),
  Chapter(
    title: (l) => l.chapter4Title,
    summary: (l) => l.chapter4Summary,
    files: const [
      'lib/bridge/battle.dart',
      'lib/game/script_errors_page.dart',
      'lib/game/formula_lab.dart',
      'lua/src/formulas.tl',
      'lua/src/formulas_faulty.lua',
    ],
    page: (_) => const ScriptErrorsPage(),
  ),
  Chapter(
    title: (l) => l.chapter5Title,
    summary: (l) => l.chapter5Summary,
    files: const [
      'lib/chapters/worker_page.dart',
      'lib/chapters/typed_worker.dart',
      'lua/src/chapters/worker.lua',
    ],
    page: (_) => const WorkerPage(),
  ),
  Chapter(
    title: (l) => l.chapter6Title,
    summary: (l) => l.chapter6Summary,
    files: const ['lib/ui/gallery.dart', 'lua/src/ui/'],
    route: '/ui',
  ),
  Chapter(
    title: (l) => l.chapter7Title,
    summary: (l) => l.chapter7Summary,
    files: const ['lib/ui/remote_page.dart', 'assets/remote/'],
    route: '/remote',
  ),
  Chapter(
    title: (l) => l.chapter8Title,
    summary: (l) => l.chapter8Summary,
    files: const [
      'lib/chapters/canvas_page.dart',
      'lua/src/chapters/canvas.lua',
    ],
    page: (_) => const CanvasPage(),
  ),
  Chapter(
    title: (l) => l.chapter9Title,
    summary: (l) => l.gameDemoSubtitle,
    files: const ['lib/bridge/battle.dart', 'lib/game/', 'lua/src/cards.tl'],
    page: (_) => const GameDemoPage(),
  ),
];
