import 'package:flutter_lua_bridge_codegen/flutter_lua_bridge_codegen.dart';
import 'package:flutter_lua_bridge_codegen/src/builders/options.dart';
import 'package:test/test.dart';

void main() {
  test('formats nested nullable bridge types', () {
    const type = BridgeType(
      'Map',
      arguments: [
        BridgeType('String'),
        BridgeType('List', arguments: [BridgeType('int')]),
      ],
      nullable: true,
    );

    expect(type.dart, 'Map<String, List<int>>?');
    expect(type.nonNullable.dart, 'Map<String, List<int>>');
  });

  test('renders nested nullable collection types', () {
    const type = BridgeType(
      'Map',
      arguments: [
        BridgeType('String'),
        BridgeType('List', arguments: [BridgeType('int')], nullable: true),
      ],
    );

    expect(type.dart, 'Map<String, List<int>?>');
    expect(type.nonNullable.dart, 'Map<String, List<int>?>');
  });

  test('builder options default to the conventional layout', () {
    final options = BridgeOptions.parse(const {});
    expect(options.contracts, 'lib/bridge');
    expect(options.types, 'lua/types');
    expect(options.sources, 'lua/src');
    expect(options.output, 'assets/lua');
  });

  test('builder options are validated', () {
    final options = BridgeOptions.parse(const {'contracts': 'lib/api'});
    expect(options.contracts, 'lib/api');
    expect(() => BridgeOptions.parse(const {'typo': 1}), throwsArgumentError);
    expect(
      () => BridgeOptions.parse(const {'output': '../elsewhere'}),
      throwsArgumentError,
    );
    // The safety levels are gone; the option says so instead of "unknown".
    expect(
      () => BridgeOptions.parse(const {'optimization': 'O1'}),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '${e.message}',
          'message',
          contains('was removed'),
        ),
      ),
    );
  });

  test('contract names follow the path below the contracts directory', () {
    const options = BridgeOptions();
    expect(options.contractName('lib/bridge/battle.dart'), 'battle');
    expect(options.contractName('lib/bridge/game/battle.dart'), 'game.battle');
    expect(options.contractName('lib/other/battle.dart'), 'battle');
  });
}
