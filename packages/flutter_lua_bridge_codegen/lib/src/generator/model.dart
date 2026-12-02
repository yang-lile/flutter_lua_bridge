import 'dart:convert';

/// Contract model shared by the Dart, Lua and Teal emitters.
class BridgeType {
  const BridgeType(
    this.name, {
    this.arguments = const [],
    this.nullable = false,
  });
  final String name;
  final List<BridgeType> arguments;
  final bool nullable;
  String get dart =>
      '$name${arguments.isEmpty ? '' : '<${arguments.map((t) => t.dart).join(', ')}>'}${nullable ? '?' : ''}';
  BridgeType get nonNullable => BridgeType(name, arguments: arguments);
}

class BridgeField {
  /// [named] tells how the value is passed in Dart: as a named argument of
  /// the method, or of the data class constructor.
  const BridgeField(this.name, this.luaName, this.type, {this.named = false});
  final String name, luaName;
  final BridgeType type;
  final bool named;
}

class BridgeMethod {
  const BridgeMethod(
    this.name,
    this.luaName,
    this.result,
    this.parameters, {
    this.isAsync = false,
  });
  final String name, luaName;

  /// The result type; for an asynchronous method, the type the future
  /// completes with.
  final BridgeType result;
  final List<BridgeField> parameters;

  /// The Dart declaration returns a `Future`: the call may wait for
  /// asynchronous Dart APIs. Lua sees an ordinary function either way.
  final bool isAsync;
}

class BridgeApi {
  const BridgeApi(this.name, this.module, this.isLua, this.methods);
  final String name, module;

  /// True for an interface implemented in Lua, false for one implemented in
  /// Dart.
  final bool isLua;
  final List<BridgeMethod> methods;
}

class BridgeData {
  const BridgeData(this.name, this.fields);
  final String name;
  final List<BridgeField> fields;
}

class BridgeEnum {
  const BridgeEnum(this.name, this.values);
  final String name;
  final Map<String, String> values;
}

class BridgeSchema {
  const BridgeSchema({
    required this.name,
    required this.apis,
    required this.data,
    required this.enums,
  });

  /// The contract library's name, e.g. `battle` for `lib/bridge/battle.dart`.
  final String name;
  final List<BridgeApi> apis;
  final List<BridgeData> data;
  final List<BridgeEnum> enums;

  /// The Lua module holding the generated protocol glue. Lua and Teal
  /// implementations `require` it.
  String get bridgeModule => '${name}_bridge';

  /// Identifies what a Lua script sees of the contract: the interfaces with
  /// their modules, the Lua names and types of methods, fields and enum
  /// values. Two contracts with the same fingerprint accept the same
  /// scripts. Dart-only details (Dart names behind `@LuaName`, whether a
  /// method returns a `Future`, the order of declarations) do not count.
  String get fingerprint {
    final lines = <String>[
      for (final item in enums)
        'enum ${item.name}: ${(item.values.values.toList()..sort()).join(',')}',
      for (final item in data)
        'data ${item.name}: ${(item.fields.map((f) => '${f.luaName}:${f.type.dart}').toList()..sort()).join(',')}',
      for (final api in apis)
        for (final method in api.methods)
          '${api.isLua ? 'lua' : 'dart'} ${api.name} ${api.module} '
              '${method.luaName}(${method.parameters.map((p) => p.type.dart).join(',')})'
              ':${method.result.dart}',
    ]..sort();
    // FNV-1a, 64 bits.
    var hash = 0xcbf29ce484222325;
    for (final byte in utf8.encode(lines.join('\n'))) {
      hash = (hash ^ byte) * 0x100000001b3;
    }
    String half(int value) => value.toRadixString(16).padLeft(8, '0');
    return half(hash >>> 32) + half(hash & 0xffffffff);
  }

  /// The name of the generated Dart constant that holds [fingerprint]:
  /// `battleContractFingerprint` for the contract `battle`.
  String get fingerprintConstant {
    final words = name.split(RegExp('[._]+')).where((w) => w.isNotEmpty);
    final camel = words.map((w) => w[0].toUpperCase() + w.substring(1)).join();
    return '${camel[0].toLowerCase()}${camel.substring(1)}ContractFingerprint';
  }
}
