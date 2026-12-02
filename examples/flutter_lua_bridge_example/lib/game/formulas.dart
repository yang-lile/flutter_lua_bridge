// 战斗公式的两种实现，都实现同一个接口 BattleFormulas（定义在契约
// lib/bridge/battle.dart 中）。战斗逻辑只依赖这个接口，用开关切换实现。
import '../bridge/battle.dart';
import '../l10n/app_localizations.dart';

export '../bridge/battle.dart' show BattleFormulas;

/// 公式由谁计算
enum FormulaBackend {
  /// 纯 Dart 参考实现，不经过 Lua；用作基准。
  dart('Dart'),

  /// lua/src/formulas.tl，通过生成的 FormulasApiClient 调用；出错时抛
  /// LuaBridgeException。
  lua('Lua');

  const FormulaBackend(this.label);

  final String label;

  String description(AppLocalizations l10n) => switch (this) {
    dart => l10n.backendDartDescription,
    lua => l10n.backendLuaDescription,
  };
}

/// 与 lua/src/formulas.tl 逐行对应的 Dart 实现。
///
/// 两边的浮点运算顺序一致，所以同一个 [Roll] 得到同样的结果；测试用它
/// 验证两种实现打出的战斗完全相同。
class DartFormulas implements BattleFormulas {
  const DartFormulas();

  static Damage _damage(
    double base,
    int defense,
    int softness,
    double critRate,
    double critDamage,
    Roll roll,
  ) {
    var amount = base * (1 - defense / (defense + softness));
    final critical = roll.crit < critRate;
    if (critical) amount = amount * critDamage;
    amount = amount * (0.9 + roll.variance * 0.2);
    final floor = amount.floor();
    return Damage(amount: floor < 1 ? 1 : floor, critical: critical);
  }

  @override
  Damage physicalDamage(
    Fighter attacker,
    Fighter defender,
    double multiplier,
    Roll roll,
  ) => _damage(
    attacker.attack * multiplier,
    defender.physicalDefense,
    100,
    attacker.critRate,
    attacker.critDamage,
    roll,
  );

  @override
  Damage magicDamage(
    Fighter attacker,
    Fighter defender,
    double multiplier,
    Roll roll,
  ) => _damage(
    attacker.magicAttack * multiplier,
    defender.magicDefense,
    80,
    attacker.magicCritRate,
    attacker.critDamage,
    roll,
  );

  @override
  int heal(Fighter caster, int base) =>
      (base * (1 + caster.magicAttack / 200)).floor();

  @override
  List<int> actionOrder(List<Fighter> fighters) {
    final order = [
      for (var i = 0; i < fighters.length; i++)
        if (fighters[i].hp > 0) i,
    ];
    order.sort((a, b) {
      final bySpeed = fighters[b].speed.compareTo(fighters[a].speed);
      return bySpeed != 0 ? bySpeed : a.compareTo(b);
    });
    return order;
  }
}
