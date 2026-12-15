// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'flutter_lua_bridge 分步示例';

  @override
  String get homeIntro => '每一章在前几章的基础上加一项能力。打开一章试一试，列出的文件就是要读的代码。';

  @override
  String get chapterFiles => '文件';

  @override
  String get luaSource => 'Lua 源码';

  @override
  String get run => '运行';

  @override
  String get chapter1Title => '运行 Lua，读取结果';

  @override
  String get chapter1Summary => 'LuaRuntime、run、全局变量、toDart、调用 Lua 函数';

  @override
  String get chapter1Intro =>
      '下面的 Lua 文件设置了一些全局变量，像一个值可以计算的配置文件。Dart 用 lua.run 运行它，用 lua[\'名字\'] 读取全局变量，用 toDart() 复制表，再调用 Lua 函数 greeting。';

  @override
  String get chapter2Title => 'Lua 调用 Dart 函数';

  @override
  String get chapter2Summary => 'lua.function，以及返回 Future 的异步函数';

  @override
  String get chapter2Intro =>
      'Dart 把两个函数注册成 Lua 全局变量。format_price 立即返回；fetch_user 返回 Future，就像一次网络请求。Lua 用同样的方式调用它们，等 fetch_user 的时候界面照常运行。Dart 用 callAsync 运行这段代码，Lua 才能等待。用户 404 会让 Future 失败，在 Lua 里就是一个错误。';

  @override
  String get chapter3Title => '类型安全的契约';

  @override
  String get chapter3Summary =>
      '@LuaApi / @DartApi、build_runner 和 Teal：不用把名字写成字符串';

  @override
  String get chapter3Intro =>
      'lib/bridge/scenarios.dart 用 Dart 抽象类声明接口，build_runner 据此生成 Dart 客户端、宿主注册代码和 Teal 类型声明。同一个契约有四种实现：纯 Lua、构建时做类型检查的 Teal、运行时选择公式的 Lua，以及调用 Dart（@DartApi）的 Lua，其中还有一个异步方法。';

  @override
  String get chapter3Smallest => '最小的契约：BasicApi.run()';

  @override
  String get chapter4Title => '脚本出错时';

  @override
  String get chapter4Summary => '结果类型不对、运行出错时异常里有什么，以及一次调用的开销';

  @override
  String get chapter5Title => '后台 isolate：LuaWorker';

  @override
  String get chapter5Summary => '长时间的 Lua 计算不卡界面；超时与中断';

  @override
  String get chapter5Intro =>
      'LuaRuntime 在创建它的 isolate 上运行。不开后台 isolate 时，耗时的 Lua 调用直接占住界面线程，应用会卡住直到它返回：注意转圈动画会停住。LuaWorker 在后台 isolate 上运行自己的 runtime，动画照常转动。两个都运行一次，对比界面卡住的时间。超时连死循环也能停下。Lua 必须留在界面线程上时，给 runtime 设置时间上限，本会卡死应用的脚本就变成一个错误。';

  @override
  String get chapter5OnUi => '不开 isolate：Lua 直接在界面线程上运行';

  @override
  String get chapter5OnWorker => 'LuaWorker：Lua 在后台 isolate 上运行';

  @override
  String get chapter5Forever => '死循环，500 毫秒超时';

  @override
  String get chapter5ForeverOnUi => '界面线程上的死循环，200 毫秒时间上限';

  @override
  String get chapter5Typed => '类型化契约放进 worker：typed_worker.dart';

  @override
  String chapter5Stall(int ms) {
    return '界面卡住 $ms 毫秒';
  }

  @override
  String get chapter6Title => '用 Lua 写界面';

  @override
  String get chapter6Summary => 'LuaView、Material 和 Cupertino 组件、Lua 实例之间的路由';

  @override
  String get chapter7Title => '远程下发 Lua';

  @override
  String get chapter7Summary => '校验 bundle、缓存、从坏版本回退';

  @override
  String get chapter8Title => '画布：Lua 决定画什么';

  @override
  String get chapter8Summary => 'LuaWorker 每帧给出显示列表，Dart 负责绘制';

  @override
  String get chapter8Intro =>
      'Lua 每帧返回一个图形列表，由 CustomPainter 画出来。不管有多少图形，每帧只跨一次边界；这次调用在 LuaWorker 里执行，界面 isolate 只负责绘制。';

  @override
  String get pause => '暂停';

  @override
  String get resume => '继续';

  @override
  String get chapter9Title => '完整应用：抽卡战斗游戏';

  @override
  String get luaVersion => 'Lua version';

  @override
  String get randomValueA => 'Random value A';

  @override
  String get randomValueB => 'Random value B';

  @override
  String get gameDemoSubtitle => 'Lua 卡牌与公式经类型化接口互操作，可切换到 Dart 参考实现';

  @override
  String get gameDemo => '游戏Demo';

  @override
  String get gameDemoTitle => '抽卡战斗游戏 Demo';

  @override
  String get availableCards => '可用卡牌';

  @override
  String get selectBattleScene => '选择战斗场景';

  @override
  String get balancedBattle => '平衡对战';

  @override
  String get healerTest => '治疗测试';

  @override
  String get speedTest => '速度测试';

  @override
  String get tankTest => '坦克测试';

  @override
  String get initializing => 'Initializing...';

  @override
  String get loadingLua => 'Loading Lua...';

  @override
  String get loadingCards => 'Loading cards...';

  @override
  String get ready => 'Ready!';

  @override
  String get loadFailed => '加载失败';

  @override
  String get retry => '重试';

  @override
  String get close => '关闭';

  @override
  String get edit => '编辑';

  @override
  String get save => '保存';

  @override
  String get cancel => '取消';

  @override
  String get reset => '重置';

  @override
  String get skills => '技能';

  @override
  String get hp => '生命值';

  @override
  String get attack => '物理攻击';

  @override
  String get magicAttack => '法术攻击';

  @override
  String get physicalDefense => '物理防御';

  @override
  String get magicDefense => '法术防御';

  @override
  String get speed => '速度';

  @override
  String get critRate => '暴击率';

  @override
  String get critDamage => '暴击伤害';

  @override
  String cooldownTurns(int cd) {
    return '冷却: $cd回合';
  }

  @override
  String get battleResult => '战斗结果';

  @override
  String get teamAWins => '蓝方胜利';

  @override
  String get teamBWins => '红方胜利';

  @override
  String get draw => '平局';

  @override
  String totalTurns(int turns) {
    return '总回合数: $turns';
  }

  @override
  String get battleLogs => '战斗日志';

  @override
  String get teamA => '蓝方 (Team A)';

  @override
  String get teamB => '红方 (Team B)';

  @override
  String get errorPrefix => 'Error: ';

  @override
  String get battleArenaTitle => '战斗竞技场';

  @override
  String get continueLabel => '继续';

  @override
  String get pauseLabel => '暂停';

  @override
  String get preparingForBattle => '准备战斗';

  @override
  String turnNumber(int turn) {
    return '第 $turn 回合';
  }

  @override
  String get battlePaused => '战斗暂停';

  @override
  String get battleResumed => '战斗继续';

  @override
  String get battleEndedNoAction => '战斗结束 - 无行动单位';

  @override
  String stunnedCannotAct(String name) {
    return '$name 眩晕中，无法行动';
  }

  @override
  String preparingAttack(String name) {
    return '$name 准备攻击';
  }

  @override
  String attackArrow(String attacker, String target) {
    return '$attacker → $target';
  }

  @override
  String usesSkill(String name, String skill) {
    return '$name 使用 $skill!';
  }

  @override
  String normalAttackAction(String name) {
    return '$name 普通攻击';
  }

  @override
  String fallenDown(String name) {
    return '$name 倒下了！';
  }

  @override
  String get teamBlue => '蓝方';

  @override
  String get teamRed => '红方';

  @override
  String get startBattle => '开始';

  @override
  String get vsLabel => 'VS';

  @override
  String get critLabel => '暴击! ';

  @override
  String get battleRecord => '战斗记录';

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
    return '冷却 $cd';
  }

  @override
  String editCardTitle(String name) {
    return '编辑 $name';
  }

  @override
  String get saveChanges => '保存';

  @override
  String get resetToDefault => '重置为默认值';

  @override
  String get basicInfo => '基础信息';

  @override
  String get nameLabel => '名称';

  @override
  String get descriptionLabel => '描述';

  @override
  String get basicAttributes => '基础属性';

  @override
  String get hpFull => '生命值 (HP)';

  @override
  String get physicalAttack => '物理攻击';

  @override
  String get magicAttackLabel => '法术攻击';

  @override
  String get physicalDefenseLabel => '物理防御';

  @override
  String get magicDefenseLabel => '法术防御';

  @override
  String get speedLabelFull => '速度';

  @override
  String get critAttributes => '暴击属性';

  @override
  String get critRateLabel => '暴击率';

  @override
  String get critDamageLabel => '暴击伤害';

  @override
  String get unitPoint => '点';

  @override
  String get unitPercent => '%';

  @override
  String get unitMultiplier => '倍';

  @override
  String get powerEvaluation => '战斗力评估';

  @override
  String get powerLevelCommon => '普通';

  @override
  String get powerLevelExcellent => '优秀';

  @override
  String get powerLevelRare => '稀有';

  @override
  String get powerLevelEpic => '史诗';

  @override
  String get powerLevelLegendary => '传说';

  @override
  String get resetChangesTitle => '重置修改';

  @override
  String get resetChangesMessage => '确定要重置所有修改吗？此操作不可撤销。';

  @override
  String cardSavedMessage(String name) {
    return '$name 已保存';
  }

  @override
  String pleaseEnter(String field) {
    return '请输入$field';
  }

  @override
  String get requiredField => '必填';

  @override
  String get pleaseEnterNumber => '请输入数字';

  @override
  String get pleaseEnterInteger => '请输入整数';

  @override
  String get switchLanguage => '切换语言';

  @override
  String get formulaBackend => '公式实现';

  @override
  String get formulaBackendHint => 'Lua 公式，或 Dart 参考实现';

  @override
  String get animateBattle => '播放战斗动画';

  @override
  String get instantBattleHint => '关闭后瞬时模拟，显示结果与耗时';

  @override
  String simulatedIn(String backend, String ms) {
    return '$backend：模拟耗时 $ms ms';
  }

  @override
  String formulaFailed(String message) {
    return '公式出错：$message';
  }

  @override
  String get scriptErrors => '脚本出错时';

  @override
  String get scriptErrorsSubtitle => '脚本有缺陷时桥接报告什么，以及一次调用的开销';

  @override
  String get scriptLabel => 'Lua 脚本';

  @override
  String get correctScript => '正常的 formulas.lua';

  @override
  String get faultyScript => '有缺陷的 formulas_faulty.lua';

  @override
  String get faultyScriptHint =>
      'physicalDamage 返回字符串，magicDamage 抛错，heal 返回浮点数';

  @override
  String get callResults => '每个方法调用一次';

  @override
  String get benchmark => '性能基准';

  @override
  String get benchmarkHint =>
      '在后台 isolate 中用独立的 LuaRuntime 运行；公式调用单位 µs，整场战斗单位 ms（含卡牌接口调用）';

  @override
  String get runBenchmark => '运行基准';

  @override
  String get benchmarkRunning => '运行中…';

  @override
  String get perBattle => '整场战斗';

  @override
  String get chapter5Running => '运行中…';

  @override
  String get chapter5Spinner => '界面每一帧的间隔：又高又红的一条就是卡顿';

  @override
  String get galleryQuote1 => 'Lua 负责描述界面，Flutter 负责画出来。';

  @override
  String get galleryQuote2 => '只有读到变化数据的组件才会重新渲染。';

  @override
  String get galleryQuote3 => '每个路由都是一个独立的 Lua 实例。';

  @override
  String get remoteTitle => '远程下发';

  @override
  String get remoteVersion1 => '1.0.0：计数器';

  @override
  String get remoteVersion2 => '2.0.0：加了跳转和异步调用';

  @override
  String get remoteVersion3 => '3.0.0：首帧报错的坏版本';

  @override
  String get remoteReload => '重新加载';

  @override
  String get remotePublished => '服务器发布的版本';

  @override
  String get remoteOffline => '断网（服务器返回 503）';

  @override
  String get remoteClearCache => '清空缓存';

  @override
  String remoteShowing(String version) {
    return '正在显示：$version';
  }

  @override
  String remoteVersionFrom(String version, String origin) {
    return '$version（$origin）';
  }

  @override
  String remoteGood(String versions) {
    return '可用版本：$versions';
  }

  @override
  String remoteBad(String versions) {
    return '坏版本：$versions';
  }

  @override
  String remoteNone(String error) {
    return '没有可用版本：$error';
  }

  @override
  String get remoteLog => '日志';

  @override
  String remoteLoaded(String version) {
    return '载入 $version';
  }

  @override
  String remoteSkipped(String loaded, String problems) {
    return '$loaded，跳过：$problems';
  }

  @override
  String remoteError(String error) {
    return '错误：$error';
  }

  @override
  String get remoteFromServer => '来自服务器';

  @override
  String get remoteFromCache => '来自缓存';

  @override
  String get remoteBuiltIn => '内置版本';

  @override
  String canvasStatus(int frames, String ms) {
    return '帧数：$frames，draw()：$ms 毫秒';
  }

  @override
  String get backendDartDescription => '纯 Dart 参考实现，不经过 Lua';

  @override
  String get backendLuaDescription =>
      '通过生成的客户端调用 lua/src/formulas.tl，出错时抛 LuaBridgeException';

  @override
  String get listSeparator => '、';
}
