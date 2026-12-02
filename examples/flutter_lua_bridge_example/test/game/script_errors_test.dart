import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_lua_bridge_example/game/formula_lab.dart';
import 'package:flutter_lua_bridge_example/game/formulas.dart';
import 'package:flutter_lua_bridge_example/game/game_scripts.dart';

import 'game_test_helpers.dart';

void main() {
  test('a correct script returns values', () async {
    final scripts = GameScripts.create(await gameSources());
    try {
      final outcomes = probeFormulas(scripts);
      expect(outcomes.every((call) => call.ok), isTrue);
      expect(outcomes.first.text, 'Damage(amount: 73, critical: false)');
    } finally {
      scripts.close();
    }
  });

  test('the exceptions say what is wrong with a faulty script', () async {
    final scripts = GameScripts.create(
      await gameSources(formulas: 'formulas_faulty.lua'),
    );
    try {
      final outcomes = probeFormulas(scripts);
      // A wrong result type: the path leads to the value.
      expect(outcomes[0].text, startsWith('LuaTypeException (type)'));
      expect(
        outcomes[0].text,
        contains('path: FormulasApi.physicalDamage.result.amount'),
      );
      expect(outcomes[0].text, contains('expected: Lua integer'));
      // An error raised by Lua: the message and the traceback have the line.
      expect(outcomes[1].text, startsWith('LuaBridgeException (runtime)'));
      expect(outcomes[1].text, contains('magic formula crashed'));
      expect(outcomes[1].detail, contains('stack traceback'));
      expect(outcomes[1].detail, contains('formulas'));
      // A float where the contract says int.
      expect(outcomes[2].text, contains('path: FormulasApi.heal.result'));
      expect(outcomes[2].text, contains('actual: 225.0'));
      expect(outcomes[3].ok, isTrue);
    } finally {
      scripts.close();
    }
  });

  test('the benchmark measures every backend', () async {
    final rows = benchmarkFormulas(
      await gameSources(),
      iterations: 50,
      battles: 2,
    );
    expect(rows.map((r) => r.backend), FormulaBackend.values);
    for (final row in rows) {
      expect(row.physicalDamage, greaterThan(0));
      expect(row.battle, greaterThan(0));
    }
  });
}
