import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'scenarios.g.dart';

/// One DTO is shared by all four examples so the tests exercise the same
/// generated boundary with different implementation strategies.
class CalculationInput {
  const CalculationInput({
    required this.base,
    required this.multiplier,
    required this.add,
    required this.operation,
  });

  final int base;
  final int multiplier;
  final int add;
  final String operation;
}

class CalculationResult {
  const CalculationResult({required this.value, required this.implementation});

  final int value;
  final String implementation;
}

@LuaApi(module: 'pure_lua')
abstract class PureLuaApi {
  CalculationResult calculate(CalculationInput input);
}

@LuaApi(module: 'pure_teal')
abstract class PureTealApi {
  CalculationResult calculate(CalculationInput input);
}

@LuaApi(module: 'dynamic_lua')
abstract class DynamicLuaApi {
  CalculationResult calculate(CalculationInput input);
}

@LuaApi(module: 'dart_host')
abstract class DartHostLuaApi {
  CalculationResult calculate(CalculationInput input);

  /// Waits for [ScenarioHostApi.fetchBonus]. A method whose Lua may wait for
  /// an asynchronous Dart method returns a `Future`.
  Future<CalculationResult> calculateWithBonus(CalculationInput input);
}

@DartApi(module: 'host')
abstract class ScenarioHostApi {
  int clamp(int value, int minimum, int maximum);
  String label(String name);

  /// Stands for a network request or a database query. Lua calls it like
  /// any other function and gets the value.
  Future<int> fetchBonus(String operation);
}
