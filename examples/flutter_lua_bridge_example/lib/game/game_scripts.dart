// 游戏的 Lua 脚本：一个 LuaRuntime，加载卡牌模块和公式模块。
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

import '../bridge/battle.dart';
import 'formulas.dart';
import 'models.dart';

/// 由 build_runner 编译到 assets/lua/ 的模块
class GameSources {
  const GameSources({required this.cards, required this.formulas});

  /// 读取资产。[formulas] 可以换成 `formulas_faulty.lua` 来演示故障脚本。
  static Future<GameSources> load(
    AssetBundle bundle, {
    String formulas = 'formulas.lua',
  }) async {
    Future<String> read(String name) => bundle.loadString('assets/lua/$name');
    return GameSources(
      cards: await read('cards.lua'),
      formulas: await read(formulas),
    );
  }

  final String cards;

  /// 公式实现，以模块名 `formulas` 加载
  final String formulas;
}

class GameScripts {
  GameScripts._(this.runtime, this.cards, this.lua);

  /// 在当前 isolate 创建运行时并加载全部模块
  factory GameScripts.create(GameSources sources) {
    final runtime = LuaRuntime.create();
    try {
      return GameScripts._(
        runtime,
        CardApiClient.load(runtime: runtime, source: sources.cards),
        FormulasApiClient.load(runtime: runtime, source: sources.formulas),
      );
    } catch (_) {
      runtime.close();
      rethrow;
    }
  }

  static Future<GameScripts> load(AssetBundle bundle) async =>
      GameScripts.create(await GameSources.load(bundle));

  final LuaRuntime runtime;
  final CardApiClient cards;

  /// Lua 公式；客户端本身就实现了 [BattleFormulas]。
  final FormulasApiClient lua;

  /// 用 [backend] 计算的公式
  BattleFormulas formulas(FormulaBackend backend) => switch (backend) {
    FormulaBackend.dart => const DartFormulas(),
    FormulaBackend.lua => lua,
  };

  /// 卡牌目录
  List<MonsterCard> catalog() => [
    for (final spec in cards.catalog()) MonsterCard.fromSpec(spec),
  ];

  Effect? passive(
    MonsterCard card,
    PassiveTrigger trigger, {
    MonsterCard? target,
  }) => cards.passive(
    card.id,
    trigger,
    card.toFighter(),
    (target ?? card).toFighter(),
  );

  Effect? skillEffect(MonsterCard card, MonsterCard target, double roll) =>
      cards.skillEffect(card.id, target.toFighter(), roll);

  void close() => runtime.close();
}
