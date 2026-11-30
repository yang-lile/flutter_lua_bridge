import 'scenarios.dart';

/// The Dart side of [ScenarioHostApi]: the functions that
/// `lua/src/dart_host.lua` calls.
class ScenarioHost implements ScenarioHostApi {
  @override
  int clamp(int value, int minimum, int maximum) =>
      value.clamp(minimum, maximum).toInt();

  @override
  String label(String name) => 'host:$name';

  /// Stands for a network request: answers after a delay, and fails for the
  /// operation `offline`.
  @override
  Future<int> fetchBonus(String operation) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (operation == 'offline') throw StateError('no connection');
    return operation.length;
  }
}
