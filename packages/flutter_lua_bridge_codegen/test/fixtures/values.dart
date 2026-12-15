import 'dart:typed_data';

import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'values.g.dart';

enum Mode {
  @LuaName('easy_mode')
  easy,
  hard,
}

class Payload {
  const Payload({
    required this.count,
    required this.ratio,
    required this.enabled,
    required this.text,
    required this.note,
    required this.mode,
    required this.items,
    required this.scores,
  });
  @LuaName('total')
  final int count;
  final double ratio;
  final bool enabled;
  final String text;
  final String? note;
  final Mode mode;
  final List<int> items;
  final Map<String, int> scores;
}

@LuaApi(module: 'values')
abstract class ValuesApi {
  Payload echo(Payload value);
  List<Payload> team(List<Payload> values);
  Map<String, List<int>> scores(Map<String, List<int>> values);
  String? text(String? value);
  int add(int a, {required int b});
  void notify(String message);
  Uint8List bytes(Uint8List value);
  Uint8List? digest(List<Uint8List> parts);
}

@DartApi(module: 'callbacks')
abstract class CallbacksApi {
  Payload echo(Payload value);
  void notify(String message);
  Uint8List reverse(Uint8List value);
}
