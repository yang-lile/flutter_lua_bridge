import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'failures.g.dart';

/// A data class with positional constructor parameters.
class Point {
  const Point(this.x, this.y);
  final int x;
  final int y;
}

/// A plain interface: the generated client implements it, and so can Dart
/// code.
abstract interface class Halver {
  int half(int value);
  Point move(Point point, int by);
  void ping();

  /// Waits for [ClockApi] in Lua, then halves like [half].
  Future<int> halfLater(int value);

  /// Calls the asynchronous [ClockApi] without waiting for it: an error.
  int syncWait(int value);
}

/// Implemented in Dart, asynchronously; Lua calls it as plain functions.
@DartApi(module: 'clock')
abstract class ClockApi {
  Future<int> later(int value);
  Future<void> tick();
}

@LuaApi(module: 'halver')
abstract class HalverApi implements Halver {}
