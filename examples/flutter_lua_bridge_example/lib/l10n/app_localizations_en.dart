// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'flutter_lua_bridge step by step';

  @override
  String get homeIntro =>
      'Each chapter adds one ability to the previous ones. Open a chapter to try it; the files it lists are the code to read.';

  @override
  String get chapterFiles => 'Files';

  @override
  String get luaSource => 'Lua source';

  @override
  String get run => 'Run';

  @override
  String get chapter1Title => 'Run Lua and read the results';

  @override
  String get chapter1Summary =>
      'LuaRuntime, run, globals, toDart, calling a Lua function';

  @override
  String get chapter1Intro =>
      'The Lua file below sets globals, like a configuration file whose values can be computed. Dart runs it with lua.run, reads each global with lua[\'name\'], copies tables with toDart(), and calls the Lua function greeting.';

  @override
  String get chapter2Title => 'Lua calls Dart functions';

  @override
  String get chapter2Summary =>
      'lua.function, and asynchronous functions that return a Future';

  @override
  String get chapter2Intro =>
      'Dart registers two functions as Lua globals. format_price returns at once; fetch_user returns a Future, like a network request. Lua calls both the same way, and while it waits for fetch_user the app keeps running. Dart runs the chunk with callAsync, which is what lets Lua wait. For user 404 the Future fails, which is an error in Lua.';

  @override
  String get chapter3Title => 'Typed contracts';

  @override
  String get chapter3Summary =>
      '@LuaApi / @DartApi, build_runner and Teal: no names written as strings';

  @override
  String get chapter3Intro =>
      'lib/bridge/scenarios.dart declares the API as Dart abstract classes; build_runner generates the Dart clients, the host registration and the Teal declarations from it. The same contract is implemented four ways: plain Lua, Teal type checked at build time, Lua choosing a formula at run time, and Lua calling Dart (@DartApi), here also asynchronously.';

  @override
  String get chapter3Smallest => 'The smallest contract: BasicApi.run()';

  @override
  String get chapter4Title => 'When a script fails';

  @override
  String get chapter4Summary =>
      'What the exception says about a wrong result and a runtime error, and what a call costs';

  @override
  String get chapter5Title => 'A background isolate: LuaWorker';

  @override
  String get chapter5Summary =>
      'Long Lua work without freezing the UI; timeout and interrupt';

  @override
  String get chapter5Intro =>
      'A LuaRuntime runs on the isolate that created it. Without a background isolate, a long Lua call runs on the UI thread and the app freezes until it returns: watch the spinner stop. A LuaWorker runs a runtime of its own on a background isolate, and the spinner keeps turning. Run both and compare how long the UI stopped. A timeout stops even an endless loop. When Lua has to stay on the UI thread, a time limit on the runtime turns a script that would freeze the app into an error.';

  @override
  String get chapter5OnUi => 'No isolate: Lua runs on the UI thread';

  @override
  String get chapter5OnWorker => 'LuaWorker: Lua runs on a background isolate';

  @override
  String get chapter5Forever => 'Endless loop, 500 ms timeout';

  @override
  String get chapter5ForeverOnUi =>
      'Endless loop on the UI thread, 200 ms time limit';

  @override
  String get chapter5Typed => 'A typed contract in a worker: typed_worker.dart';

  @override
  String chapter5Stall(int ms) {
    return 'the UI stopped for $ms ms';
  }

  @override
  String get chapter6Title => 'Screens written in Lua';

  @override
  String get chapter6Summary =>
      'LuaView, Material and Cupertino widgets, routes between Lua instances';

  @override
  String get chapter7Title => 'Lua delivered over the network';

  @override
  String get chapter7Summary =>
      'Verified bundles, a cache, and falling back from a bad version';

  @override
  String get chapter8Title => 'A canvas: Lua decides what to draw';

  @override
  String get chapter8Summary =>
      'A display list per frame from a LuaWorker, painted by Dart';

  @override
  String get chapter8Intro =>
      'Lua returns a list of shapes for each frame, and a CustomPainter draws them. Whatever the number of shapes, one call crosses the boundary per frame, and it runs in a LuaWorker, so the UI isolate only paints.';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get chapter9Title => 'A whole app: a card battle game';

  @override
  String get luaVersion => 'Lua version';

  @override
  String get randomValueA => 'Random value A';

  @override
  String get randomValueB => 'Random value B';

  @override
  String get gameDemoSubtitle =>
      'Typed Lua cards and formulas, switchable with a Dart reference';

  @override
  String get gameDemo => 'Game Demo';

  @override
  String get gameDemoTitle => 'Card Battle Game Demo';

  @override
  String get availableCards => 'Available Cards';

  @override
  String get selectBattleScene => 'Select Battle Scene';

  @override
  String get balancedBattle => 'Balanced Battle';

  @override
  String get healerTest => 'Healer Test';

  @override
  String get speedTest => 'Speed Test';

  @override
  String get tankTest => 'Tank Test';

  @override
  String get initializing => 'Initializing...';

  @override
  String get loadingLua => 'Loading Lua...';

  @override
  String get loadingCards => 'Loading cards...';

  @override
  String get ready => 'Ready!';

  @override
  String get loadFailed => 'Load Failed';

  @override
  String get retry => 'Retry';

  @override
  String get close => 'Close';

  @override
  String get edit => 'Edit';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get reset => 'Reset';

  @override
  String get skills => 'Skills';

  @override
  String get hp => 'HP';

  @override
  String get attack => 'Attack';

  @override
  String get magicAttack => 'Magic Attack';

  @override
  String get physicalDefense => 'Physical Defense';

  @override
  String get magicDefense => 'Magic Defense';

  @override
  String get speed => 'Speed';

  @override
  String get critRate => 'Crit Rate';

  @override
  String get critDamage => 'Crit Damage';

  @override
  String cooldownTurns(int cd) {
    return 'Cooldown: $cd turns';
  }

  @override
  String get battleResult => 'Battle Result';

  @override
  String get teamAWins => 'Team A Wins';

  @override
  String get teamBWins => 'Team B Wins';

  @override
  String get draw => 'Draw';

  @override
  String totalTurns(int turns) {
    return 'Total Turns: $turns';
  }

  @override
  String get battleLogs => 'Battle Logs';

  @override
  String get teamA => 'Team A';

  @override
  String get teamB => 'Team B';

  @override
  String get errorPrefix => 'Error: ';

  @override
  String get battleArenaTitle => 'Battle Arena';

  @override
  String get continueLabel => 'Continue';

  @override
  String get pauseLabel => 'Pause';

  @override
  String get preparingForBattle => 'Preparing for battle';

  @override
  String turnNumber(int turn) {
    return 'Turn $turn';
  }

  @override
  String get battlePaused => 'Battle Paused';

  @override
  String get battleResumed => 'Battle Resumed';

  @override
  String get battleEndedNoAction => 'Battle Ended - No Action Units';

  @override
  String stunnedCannotAct(String name) {
    return '$name is stunned and cannot act';
  }

  @override
  String preparingAttack(String name) {
    return '$name is preparing to attack';
  }

  @override
  String attackArrow(String attacker, String target) {
    return '$attacker → $target';
  }

  @override
  String usesSkill(String name, String skill) {
    return '$name uses $skill!';
  }

  @override
  String normalAttackAction(String name) {
    return '$name Normal Attack';
  }

  @override
  String fallenDown(String name) {
    return '$name has fallen!';
  }

  @override
  String get teamBlue => 'Blue Team';

  @override
  String get teamRed => 'Red Team';

  @override
  String get startBattle => 'Start';

  @override
  String get vsLabel => 'VS';

  @override
  String get critLabel => 'CRIT! ';

  @override
  String get battleRecord => 'Battle Record';

  @override
  String turnLabel(int turn) {
    return 'T$turn';
  }

  @override
  String battleLogEntry(String attacker, String action, String target) {
    return '$attacker $action → $target';
  }

  @override
  String damageLabel(int damage, String crit) {
    return '-$damage$crit';
  }

  @override
  String hpLeftLabel(int hp) {
    return '(${hp}HP)';
  }

  @override
  String cooldownTurnsShort(int cd) {
    return 'CD $cd';
  }

  @override
  String editCardTitle(String name) {
    return 'Edit $name';
  }

  @override
  String get saveChanges => 'Save';

  @override
  String get resetToDefault => 'Reset to Default';

  @override
  String get basicInfo => 'Basic Info';

  @override
  String get nameLabel => 'Name';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get basicAttributes => 'Basic Attributes';

  @override
  String get hpFull => 'HP (Health)';

  @override
  String get physicalAttack => 'Physical Attack';

  @override
  String get magicAttackLabel => 'Magic Attack';

  @override
  String get physicalDefenseLabel => 'Physical Defense';

  @override
  String get magicDefenseLabel => 'Magic Defense';

  @override
  String get speedLabelFull => 'Speed';

  @override
  String get critAttributes => 'Critical Attributes';

  @override
  String get critRateLabel => 'Crit Rate';

  @override
  String get critDamageLabel => 'Crit Damage';

  @override
  String get unitPoint => 'pts';

  @override
  String get unitPercent => '%';

  @override
  String get unitMultiplier => 'x';

  @override
  String get powerEvaluation => 'Power Evaluation';

  @override
  String get powerLevelCommon => 'Common';

  @override
  String get powerLevelExcellent => 'Excellent';

  @override
  String get powerLevelRare => 'Rare';

  @override
  String get powerLevelEpic => 'Epic';

  @override
  String get powerLevelLegendary => 'Legendary';

  @override
  String get resetChangesTitle => 'Reset Changes';

  @override
  String get resetChangesMessage =>
      'Are you sure you want to reset all changes? This action cannot be undone.';

  @override
  String cardSavedMessage(String name) {
    return '$name saved';
  }

  @override
  String pleaseEnter(String field) {
    return 'Please enter $field';
  }

  @override
  String get requiredField => 'Required';

  @override
  String get pleaseEnterNumber => 'Please enter a number';

  @override
  String get pleaseEnterInteger => 'Please enter an integer';

  @override
  String get switchLanguage => 'Switch Language';

  @override
  String get formulaBackend => 'Formula backend';

  @override
  String get formulaBackendHint => 'The formulas in Lua, or the Dart reference';

  @override
  String get animateBattle => 'Animate the battle';

  @override
  String get instantBattleHint =>
      'Off: simulate instantly and show the result and time';

  @override
  String simulatedIn(String backend, String ms) {
    return '$backend: simulated in $ms ms';
  }

  @override
  String formulaFailed(String message) {
    return 'Formula failed: $message';
  }

  @override
  String get scriptErrors => 'When a script fails';

  @override
  String get scriptErrorsSubtitle =>
      'What the bridge reports for a bug, and what a call costs';

  @override
  String get scriptLabel => 'Lua script';

  @override
  String get correctScript => 'Correct formulas.lua';

  @override
  String get faultyScript => 'Faulty formulas_faulty.lua';

  @override
  String get faultyScriptHint =>
      'physicalDamage returns a string amount, magicDamage raises an error, heal returns a float';

  @override
  String get callResults => 'One call per method';

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkHint =>
      'Runs in a background isolate with its own LuaRuntime; formula calls in µs, full battles in ms (they include the card API calls)';

  @override
  String get runBenchmark => 'Run benchmark';

  @override
  String get benchmarkRunning => 'Running…';

  @override
  String get perBattle => 'battle';

  @override
  String get chapter5Running => 'Running…';

  @override
  String get chapter5Spinner =>
      'Time between frames of the UI: a tall red bar is a freeze';

  @override
  String get galleryQuote1 => 'Lua describes the screen, Flutter draws it.';

  @override
  String get galleryQuote2 =>
      'Only the components that read changed data render again.';

  @override
  String get galleryQuote3 => 'Every route is a Lua instance of its own.';

  @override
  String get remoteTitle => 'Remote bundles';

  @override
  String get remoteVersion1 => '1.0.0: a counter';

  @override
  String get remoteVersion2 => '2.0.0: adds a route and an asynchronous call';

  @override
  String get remoteVersion3 => '3.0.0: broken, fails on its first frame';

  @override
  String get remoteReload => 'Reload';

  @override
  String get remotePublished => 'Version the server publishes';

  @override
  String get remoteOffline => 'Offline (the server answers 503)';

  @override
  String get remoteClearCache => 'Clear the cache';

  @override
  String remoteShowing(String version) {
    return 'Showing: $version';
  }

  @override
  String remoteVersionFrom(String version, String origin) {
    return '$version ($origin)';
  }

  @override
  String remoteGood(String versions) {
    return 'Good versions: $versions';
  }

  @override
  String remoteBad(String versions) {
    return 'Bad versions: $versions';
  }

  @override
  String remoteNone(String error) {
    return 'No usable version: $error';
  }

  @override
  String get remoteLog => 'Log';

  @override
  String remoteLoaded(String version) {
    return 'Loaded $version';
  }

  @override
  String remoteSkipped(String loaded, String problems) {
    return '$loaded, skipped: $problems';
  }

  @override
  String remoteError(String error) {
    return 'Error: $error';
  }

  @override
  String get remoteFromServer => 'from the server';

  @override
  String get remoteFromCache => 'from the cache';

  @override
  String get remoteBuiltIn => 'built in';

  @override
  String canvasStatus(int frames, String ms) {
    return 'frames: $frames, draw(): $ms ms';
  }

  @override
  String get backendDartDescription =>
      'Reference implementation in Dart, without Lua';

  @override
  String get backendLuaDescription =>
      'lua/src/formulas.tl through the generated client; a failure throws LuaBridgeException';

  @override
  String get listSeparator => ', ';
}
