import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'flutter_lua_bridge step by step'**
  String get appTitle;

  /// No description provided for @homeIntro.
  ///
  /// In en, this message translates to:
  /// **'Each chapter adds one ability to the previous ones. Open a chapter to try it; the files it lists are the code to read.'**
  String get homeIntro;

  /// No description provided for @chapterFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get chapterFiles;

  /// No description provided for @luaSource.
  ///
  /// In en, this message translates to:
  /// **'Lua source'**
  String get luaSource;

  /// No description provided for @run.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get run;

  /// No description provided for @chapter1Title.
  ///
  /// In en, this message translates to:
  /// **'Run Lua and read the results'**
  String get chapter1Title;

  /// No description provided for @chapter1Summary.
  ///
  /// In en, this message translates to:
  /// **'LuaRuntime, run, globals, toDart, calling a Lua function'**
  String get chapter1Summary;

  /// No description provided for @chapter1Intro.
  ///
  /// In en, this message translates to:
  /// **'The Lua file below sets globals, like a configuration file whose values can be computed. Dart runs it with lua.run, reads each global with lua[\'name\'], copies tables with toDart(), and calls the Lua function greeting.'**
  String get chapter1Intro;

  /// No description provided for @chapter2Title.
  ///
  /// In en, this message translates to:
  /// **'Lua calls Dart functions'**
  String get chapter2Title;

  /// No description provided for @chapter2Summary.
  ///
  /// In en, this message translates to:
  /// **'lua.function, and asynchronous functions that return a Future'**
  String get chapter2Summary;

  /// No description provided for @chapter2Intro.
  ///
  /// In en, this message translates to:
  /// **'Dart registers two functions as Lua globals. format_price returns at once; fetch_user returns a Future, like a network request. Lua calls both the same way, and while it waits for fetch_user the app keeps running. Dart runs the chunk with callAsync, which is what lets Lua wait. For user 404 the Future fails, which is an error in Lua.'**
  String get chapter2Intro;

  /// No description provided for @chapter3Title.
  ///
  /// In en, this message translates to:
  /// **'Typed contracts'**
  String get chapter3Title;

  /// No description provided for @chapter3Summary.
  ///
  /// In en, this message translates to:
  /// **'@LuaApi / @DartApi, build_runner and Teal: no names written as strings'**
  String get chapter3Summary;

  /// No description provided for @chapter3Intro.
  ///
  /// In en, this message translates to:
  /// **'lib/bridge/scenarios.dart declares the API as Dart abstract classes; build_runner generates the Dart clients, the host registration and the Teal declarations from it. The same contract is implemented four ways: plain Lua, Teal type checked at build time, Lua choosing a formula at run time, and Lua calling Dart (@DartApi), here also asynchronously.'**
  String get chapter3Intro;

  /// No description provided for @chapter3Smallest.
  ///
  /// In en, this message translates to:
  /// **'The smallest contract: BasicApi.run()'**
  String get chapter3Smallest;

  /// No description provided for @chapter4Title.
  ///
  /// In en, this message translates to:
  /// **'When a script fails'**
  String get chapter4Title;

  /// No description provided for @chapter4Summary.
  ///
  /// In en, this message translates to:
  /// **'What the exception says about a wrong result and a runtime error, and what a call costs'**
  String get chapter4Summary;

  /// No description provided for @chapter5Title.
  ///
  /// In en, this message translates to:
  /// **'A background isolate: LuaWorker'**
  String get chapter5Title;

  /// No description provided for @chapter5Summary.
  ///
  /// In en, this message translates to:
  /// **'Long Lua work without freezing the UI; timeout and interrupt'**
  String get chapter5Summary;

  /// No description provided for @chapter5Intro.
  ///
  /// In en, this message translates to:
  /// **'A LuaRuntime runs on the isolate that created it. Without a background isolate, a long Lua call runs on the UI thread and the app freezes until it returns: watch the spinner stop. A LuaWorker runs a runtime of its own on a background isolate, and the spinner keeps turning. Run both and compare how long the UI stopped. A timeout stops even an endless loop. When Lua has to stay on the UI thread, a time limit on the runtime turns a script that would freeze the app into an error.'**
  String get chapter5Intro;

  /// No description provided for @chapter5OnUi.
  ///
  /// In en, this message translates to:
  /// **'No isolate: Lua runs on the UI thread'**
  String get chapter5OnUi;

  /// No description provided for @chapter5OnWorker.
  ///
  /// In en, this message translates to:
  /// **'LuaWorker: Lua runs on a background isolate'**
  String get chapter5OnWorker;

  /// No description provided for @chapter5Forever.
  ///
  /// In en, this message translates to:
  /// **'Endless loop, 500 ms timeout'**
  String get chapter5Forever;

  /// No description provided for @chapter5ForeverOnUi.
  ///
  /// In en, this message translates to:
  /// **'Endless loop on the UI thread, 200 ms time limit'**
  String get chapter5ForeverOnUi;

  /// No description provided for @chapter5Typed.
  ///
  /// In en, this message translates to:
  /// **'A typed contract in a worker: typed_worker.dart'**
  String get chapter5Typed;

  /// No description provided for @chapter5Stall.
  ///
  /// In en, this message translates to:
  /// **'the UI stopped for {ms} ms'**
  String chapter5Stall(int ms);

  /// No description provided for @chapter6Title.
  ///
  /// In en, this message translates to:
  /// **'Screens written in Lua'**
  String get chapter6Title;

  /// No description provided for @chapter6Summary.
  ///
  /// In en, this message translates to:
  /// **'LuaView, Material and Cupertino widgets, routes between Lua instances'**
  String get chapter6Summary;

  /// No description provided for @chapter7Title.
  ///
  /// In en, this message translates to:
  /// **'Lua delivered over the network'**
  String get chapter7Title;

  /// No description provided for @chapter7Summary.
  ///
  /// In en, this message translates to:
  /// **'Verified bundles, a cache, and falling back from a bad version'**
  String get chapter7Summary;

  /// No description provided for @chapter8Title.
  ///
  /// In en, this message translates to:
  /// **'A canvas: Lua decides what to draw'**
  String get chapter8Title;

  /// No description provided for @chapter8Summary.
  ///
  /// In en, this message translates to:
  /// **'A display list per frame from a LuaWorker, painted by Dart'**
  String get chapter8Summary;

  /// No description provided for @chapter8Intro.
  ///
  /// In en, this message translates to:
  /// **'Lua returns a list of shapes for each frame, and a CustomPainter draws them. Whatever the number of shapes, one call crosses the boundary per frame, and it runs in a LuaWorker, so the UI isolate only paints.'**
  String get chapter8Intro;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @chapter9Title.
  ///
  /// In en, this message translates to:
  /// **'A whole app: a card battle game'**
  String get chapter9Title;

  /// No description provided for @luaVersion.
  ///
  /// In en, this message translates to:
  /// **'Lua version'**
  String get luaVersion;

  /// No description provided for @randomValueA.
  ///
  /// In en, this message translates to:
  /// **'Random value A'**
  String get randomValueA;

  /// No description provided for @randomValueB.
  ///
  /// In en, this message translates to:
  /// **'Random value B'**
  String get randomValueB;

  /// No description provided for @gameDemoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Typed Lua cards and formulas, switchable with a Dart reference'**
  String get gameDemoSubtitle;

  /// No description provided for @gameDemo.
  ///
  /// In en, this message translates to:
  /// **'Game Demo'**
  String get gameDemo;

  /// No description provided for @gameDemoTitle.
  ///
  /// In en, this message translates to:
  /// **'Card Battle Game Demo'**
  String get gameDemoTitle;

  /// No description provided for @availableCards.
  ///
  /// In en, this message translates to:
  /// **'Available Cards'**
  String get availableCards;

  /// No description provided for @selectBattleScene.
  ///
  /// In en, this message translates to:
  /// **'Select Battle Scene'**
  String get selectBattleScene;

  /// No description provided for @balancedBattle.
  ///
  /// In en, this message translates to:
  /// **'Balanced Battle'**
  String get balancedBattle;

  /// No description provided for @healerTest.
  ///
  /// In en, this message translates to:
  /// **'Healer Test'**
  String get healerTest;

  /// No description provided for @speedTest.
  ///
  /// In en, this message translates to:
  /// **'Speed Test'**
  String get speedTest;

  /// No description provided for @tankTest.
  ///
  /// In en, this message translates to:
  /// **'Tank Test'**
  String get tankTest;

  /// No description provided for @initializing.
  ///
  /// In en, this message translates to:
  /// **'Initializing...'**
  String get initializing;

  /// No description provided for @loadingLua.
  ///
  /// In en, this message translates to:
  /// **'Loading Lua...'**
  String get loadingLua;

  /// No description provided for @loadingCards.
  ///
  /// In en, this message translates to:
  /// **'Loading cards...'**
  String get loadingCards;

  /// No description provided for @ready.
  ///
  /// In en, this message translates to:
  /// **'Ready!'**
  String get ready;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load Failed'**
  String get loadFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @skills.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get skills;

  /// No description provided for @hp.
  ///
  /// In en, this message translates to:
  /// **'HP'**
  String get hp;

  /// No description provided for @attack.
  ///
  /// In en, this message translates to:
  /// **'Attack'**
  String get attack;

  /// No description provided for @magicAttack.
  ///
  /// In en, this message translates to:
  /// **'Magic Attack'**
  String get magicAttack;

  /// No description provided for @physicalDefense.
  ///
  /// In en, this message translates to:
  /// **'Physical Defense'**
  String get physicalDefense;

  /// No description provided for @magicDefense.
  ///
  /// In en, this message translates to:
  /// **'Magic Defense'**
  String get magicDefense;

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// No description provided for @critRate.
  ///
  /// In en, this message translates to:
  /// **'Crit Rate'**
  String get critRate;

  /// No description provided for @critDamage.
  ///
  /// In en, this message translates to:
  /// **'Crit Damage'**
  String get critDamage;

  /// Skill cooldown in turns
  ///
  /// In en, this message translates to:
  /// **'Cooldown: {cd} turns'**
  String cooldownTurns(int cd);

  /// No description provided for @battleResult.
  ///
  /// In en, this message translates to:
  /// **'Battle Result'**
  String get battleResult;

  /// No description provided for @teamAWins.
  ///
  /// In en, this message translates to:
  /// **'Team A Wins'**
  String get teamAWins;

  /// No description provided for @teamBWins.
  ///
  /// In en, this message translates to:
  /// **'Team B Wins'**
  String get teamBWins;

  /// No description provided for @draw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get draw;

  /// Total battle turns
  ///
  /// In en, this message translates to:
  /// **'Total Turns: {turns}'**
  String totalTurns(int turns);

  /// No description provided for @battleLogs.
  ///
  /// In en, this message translates to:
  /// **'Battle Logs'**
  String get battleLogs;

  /// No description provided for @teamA.
  ///
  /// In en, this message translates to:
  /// **'Team A'**
  String get teamA;

  /// No description provided for @teamB.
  ///
  /// In en, this message translates to:
  /// **'Team B'**
  String get teamB;

  /// No description provided for @errorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Error: '**
  String get errorPrefix;

  /// No description provided for @battleArenaTitle.
  ///
  /// In en, this message translates to:
  /// **'Battle Arena'**
  String get battleArenaTitle;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @pauseLabel.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseLabel;

  /// No description provided for @preparingForBattle.
  ///
  /// In en, this message translates to:
  /// **'Preparing for battle'**
  String get preparingForBattle;

  /// No description provided for @turnNumber.
  ///
  /// In en, this message translates to:
  /// **'Turn {turn}'**
  String turnNumber(int turn);

  /// No description provided for @battlePaused.
  ///
  /// In en, this message translates to:
  /// **'Battle Paused'**
  String get battlePaused;

  /// No description provided for @battleResumed.
  ///
  /// In en, this message translates to:
  /// **'Battle Resumed'**
  String get battleResumed;

  /// No description provided for @battleEndedNoAction.
  ///
  /// In en, this message translates to:
  /// **'Battle Ended - No Action Units'**
  String get battleEndedNoAction;

  /// No description provided for @stunnedCannotAct.
  ///
  /// In en, this message translates to:
  /// **'{name} is stunned and cannot act'**
  String stunnedCannotAct(String name);

  /// No description provided for @preparingAttack.
  ///
  /// In en, this message translates to:
  /// **'{name} is preparing to attack'**
  String preparingAttack(String name);

  /// No description provided for @attackArrow.
  ///
  /// In en, this message translates to:
  /// **'{attacker} → {target}'**
  String attackArrow(String attacker, String target);

  /// No description provided for @usesSkill.
  ///
  /// In en, this message translates to:
  /// **'{name} uses {skill}!'**
  String usesSkill(String name, String skill);

  /// No description provided for @normalAttackAction.
  ///
  /// In en, this message translates to:
  /// **'{name} Normal Attack'**
  String normalAttackAction(String name);

  /// No description provided for @fallenDown.
  ///
  /// In en, this message translates to:
  /// **'{name} has fallen!'**
  String fallenDown(String name);

  /// No description provided for @teamBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue Team'**
  String get teamBlue;

  /// No description provided for @teamRed.
  ///
  /// In en, this message translates to:
  /// **'Red Team'**
  String get teamRed;

  /// No description provided for @startBattle.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startBattle;

  /// No description provided for @vsLabel.
  ///
  /// In en, this message translates to:
  /// **'VS'**
  String get vsLabel;

  /// No description provided for @critLabel.
  ///
  /// In en, this message translates to:
  /// **'CRIT! '**
  String get critLabel;

  /// No description provided for @battleRecord.
  ///
  /// In en, this message translates to:
  /// **'Battle Record'**
  String get battleRecord;

  /// No description provided for @turnLabel.
  ///
  /// In en, this message translates to:
  /// **'T{turn}'**
  String turnLabel(int turn);

  /// No description provided for @battleLogEntry.
  ///
  /// In en, this message translates to:
  /// **'{attacker} {action} → {target}'**
  String battleLogEntry(String attacker, String action, String target);

  /// No description provided for @damageLabel.
  ///
  /// In en, this message translates to:
  /// **'-{damage}{crit}'**
  String damageLabel(int damage, String crit);

  /// No description provided for @hpLeftLabel.
  ///
  /// In en, this message translates to:
  /// **'({hp}HP)'**
  String hpLeftLabel(int hp);

  /// No description provided for @cooldownTurnsShort.
  ///
  /// In en, this message translates to:
  /// **'CD {cd}'**
  String cooldownTurnsShort(int cd);

  /// No description provided for @editCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String editCardTitle(String name);

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveChanges;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get resetToDefault;

  /// No description provided for @basicInfo.
  ///
  /// In en, this message translates to:
  /// **'Basic Info'**
  String get basicInfo;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @basicAttributes.
  ///
  /// In en, this message translates to:
  /// **'Basic Attributes'**
  String get basicAttributes;

  /// No description provided for @hpFull.
  ///
  /// In en, this message translates to:
  /// **'HP (Health)'**
  String get hpFull;

  /// No description provided for @physicalAttack.
  ///
  /// In en, this message translates to:
  /// **'Physical Attack'**
  String get physicalAttack;

  /// No description provided for @magicAttackLabel.
  ///
  /// In en, this message translates to:
  /// **'Magic Attack'**
  String get magicAttackLabel;

  /// No description provided for @physicalDefenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Physical Defense'**
  String get physicalDefenseLabel;

  /// No description provided for @magicDefenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Magic Defense'**
  String get magicDefenseLabel;

  /// No description provided for @speedLabelFull.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedLabelFull;

  /// No description provided for @critAttributes.
  ///
  /// In en, this message translates to:
  /// **'Critical Attributes'**
  String get critAttributes;

  /// No description provided for @critRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Crit Rate'**
  String get critRateLabel;

  /// No description provided for @critDamageLabel.
  ///
  /// In en, this message translates to:
  /// **'Crit Damage'**
  String get critDamageLabel;

  /// No description provided for @unitPoint.
  ///
  /// In en, this message translates to:
  /// **'pts'**
  String get unitPoint;

  /// No description provided for @unitPercent.
  ///
  /// In en, this message translates to:
  /// **'%'**
  String get unitPercent;

  /// No description provided for @unitMultiplier.
  ///
  /// In en, this message translates to:
  /// **'x'**
  String get unitMultiplier;

  /// No description provided for @powerEvaluation.
  ///
  /// In en, this message translates to:
  /// **'Power Evaluation'**
  String get powerEvaluation;

  /// No description provided for @powerLevelCommon.
  ///
  /// In en, this message translates to:
  /// **'Common'**
  String get powerLevelCommon;

  /// No description provided for @powerLevelExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get powerLevelExcellent;

  /// No description provided for @powerLevelRare.
  ///
  /// In en, this message translates to:
  /// **'Rare'**
  String get powerLevelRare;

  /// No description provided for @powerLevelEpic.
  ///
  /// In en, this message translates to:
  /// **'Epic'**
  String get powerLevelEpic;

  /// No description provided for @powerLevelLegendary.
  ///
  /// In en, this message translates to:
  /// **'Legendary'**
  String get powerLevelLegendary;

  /// No description provided for @resetChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Changes'**
  String get resetChangesTitle;

  /// No description provided for @resetChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reset all changes? This action cannot be undone.'**
  String get resetChangesMessage;

  /// No description provided for @cardSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} saved'**
  String cardSavedMessage(String name);

  /// No description provided for @pleaseEnter.
  ///
  /// In en, this message translates to:
  /// **'Please enter {field}'**
  String pleaseEnter(String field);

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @pleaseEnterNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter a number'**
  String get pleaseEnterNumber;

  /// No description provided for @pleaseEnterInteger.
  ///
  /// In en, this message translates to:
  /// **'Please enter an integer'**
  String get pleaseEnterInteger;

  /// No description provided for @switchLanguage.
  ///
  /// In en, this message translates to:
  /// **'Switch Language'**
  String get switchLanguage;

  /// No description provided for @formulaBackend.
  ///
  /// In en, this message translates to:
  /// **'Formula backend'**
  String get formulaBackend;

  /// No description provided for @formulaBackendHint.
  ///
  /// In en, this message translates to:
  /// **'The formulas in Lua, or the Dart reference'**
  String get formulaBackendHint;

  /// No description provided for @animateBattle.
  ///
  /// In en, this message translates to:
  /// **'Animate the battle'**
  String get animateBattle;

  /// No description provided for @instantBattleHint.
  ///
  /// In en, this message translates to:
  /// **'Off: simulate instantly and show the result and time'**
  String get instantBattleHint;

  /// No description provided for @simulatedIn.
  ///
  /// In en, this message translates to:
  /// **'{backend}: simulated in {ms} ms'**
  String simulatedIn(String backend, String ms);

  /// No description provided for @formulaFailed.
  ///
  /// In en, this message translates to:
  /// **'Formula failed: {message}'**
  String formulaFailed(String message);

  /// No description provided for @scriptErrors.
  ///
  /// In en, this message translates to:
  /// **'When a script fails'**
  String get scriptErrors;

  /// No description provided for @scriptErrorsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What the bridge reports for a bug, and what a call costs'**
  String get scriptErrorsSubtitle;

  /// No description provided for @scriptLabel.
  ///
  /// In en, this message translates to:
  /// **'Lua script'**
  String get scriptLabel;

  /// No description provided for @correctScript.
  ///
  /// In en, this message translates to:
  /// **'Correct formulas.lua'**
  String get correctScript;

  /// No description provided for @faultyScript.
  ///
  /// In en, this message translates to:
  /// **'Faulty formulas_faulty.lua'**
  String get faultyScript;

  /// No description provided for @faultyScriptHint.
  ///
  /// In en, this message translates to:
  /// **'physicalDamage returns a string amount, magicDamage raises an error, heal returns a float'**
  String get faultyScriptHint;

  /// No description provided for @callResults.
  ///
  /// In en, this message translates to:
  /// **'One call per method'**
  String get callResults;

  /// No description provided for @benchmark.
  ///
  /// In en, this message translates to:
  /// **'Benchmark'**
  String get benchmark;

  /// No description provided for @benchmarkHint.
  ///
  /// In en, this message translates to:
  /// **'Runs in a background isolate with its own LuaRuntime; formula calls in µs, full battles in ms (they include the card API calls)'**
  String get benchmarkHint;

  /// No description provided for @runBenchmark.
  ///
  /// In en, this message translates to:
  /// **'Run benchmark'**
  String get runBenchmark;

  /// No description provided for @benchmarkRunning.
  ///
  /// In en, this message translates to:
  /// **'Running…'**
  String get benchmarkRunning;

  /// No description provided for @perBattle.
  ///
  /// In en, this message translates to:
  /// **'battle'**
  String get perBattle;

  /// No description provided for @chapter5Running.
  ///
  /// In en, this message translates to:
  /// **'Running…'**
  String get chapter5Running;

  /// No description provided for @chapter5Spinner.
  ///
  /// In en, this message translates to:
  /// **'Time between frames of the UI: a tall red bar is a freeze'**
  String get chapter5Spinner;

  /// No description provided for @galleryQuote1.
  ///
  /// In en, this message translates to:
  /// **'Lua describes the screen, Flutter draws it.'**
  String get galleryQuote1;

  /// No description provided for @galleryQuote2.
  ///
  /// In en, this message translates to:
  /// **'Only the components that read changed data render again.'**
  String get galleryQuote2;

  /// No description provided for @galleryQuote3.
  ///
  /// In en, this message translates to:
  /// **'Every route is a Lua instance of its own.'**
  String get galleryQuote3;

  /// No description provided for @remoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remote bundles'**
  String get remoteTitle;

  /// No description provided for @remoteVersion1.
  ///
  /// In en, this message translates to:
  /// **'1.0.0: a counter'**
  String get remoteVersion1;

  /// No description provided for @remoteVersion2.
  ///
  /// In en, this message translates to:
  /// **'2.0.0: adds a route and an asynchronous call'**
  String get remoteVersion2;

  /// No description provided for @remoteVersion3.
  ///
  /// In en, this message translates to:
  /// **'3.0.0: broken, fails on its first frame'**
  String get remoteVersion3;

  /// No description provided for @remoteReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get remoteReload;

  /// No description provided for @remotePublished.
  ///
  /// In en, this message translates to:
  /// **'Version the server publishes'**
  String get remotePublished;

  /// No description provided for @remoteOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline (the server answers 503)'**
  String get remoteOffline;

  /// No description provided for @remoteClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear the cache'**
  String get remoteClearCache;

  /// No description provided for @remoteShowing.
  ///
  /// In en, this message translates to:
  /// **'Showing: {version}'**
  String remoteShowing(String version);

  /// No description provided for @remoteVersionFrom.
  ///
  /// In en, this message translates to:
  /// **'{version} ({origin})'**
  String remoteVersionFrom(String version, String origin);

  /// No description provided for @remoteGood.
  ///
  /// In en, this message translates to:
  /// **'Good versions: {versions}'**
  String remoteGood(String versions);

  /// No description provided for @remoteBad.
  ///
  /// In en, this message translates to:
  /// **'Bad versions: {versions}'**
  String remoteBad(String versions);

  /// No description provided for @remoteNone.
  ///
  /// In en, this message translates to:
  /// **'No usable version: {error}'**
  String remoteNone(String error);

  /// No description provided for @remoteLog.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get remoteLog;

  /// No description provided for @remoteLoaded.
  ///
  /// In en, this message translates to:
  /// **'Loaded {version}'**
  String remoteLoaded(String version);

  /// No description provided for @remoteSkipped.
  ///
  /// In en, this message translates to:
  /// **'{loaded}, skipped: {problems}'**
  String remoteSkipped(String loaded, String problems);

  /// No description provided for @remoteError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String remoteError(String error);

  /// No description provided for @remoteFromServer.
  ///
  /// In en, this message translates to:
  /// **'from the server'**
  String get remoteFromServer;

  /// No description provided for @remoteFromCache.
  ///
  /// In en, this message translates to:
  /// **'from the cache'**
  String get remoteFromCache;

  /// No description provided for @remoteBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'built in'**
  String get remoteBuiltIn;

  /// No description provided for @canvasStatus.
  ///
  /// In en, this message translates to:
  /// **'frames: {frames}, draw(): {ms} ms'**
  String canvasStatus(int frames, String ms);

  /// No description provided for @backendDartDescription.
  ///
  /// In en, this message translates to:
  /// **'Reference implementation in Dart, without Lua'**
  String get backendDartDescription;

  /// No description provided for @backendLuaDescription.
  ///
  /// In en, this message translates to:
  /// **'lua/src/formulas.tl through the generated client; a failure throws LuaBridgeException'**
  String get backendLuaDescription;

  /// No description provided for @listSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
