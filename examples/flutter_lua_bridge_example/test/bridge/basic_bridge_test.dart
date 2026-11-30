import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_example/bridge/basic_bridge_demo.dart';
import 'package:flutter_lua_bridge_example/bridge/basic_api.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('BasicBridgeDemo Tests', () {
    test('should return valid Lua version and random values', () async {
      final result = await BasicBridgeDemo.run();
      expect(result, isA<LuaSuccess<RandomResult>>());
      final value = (result as LuaSuccess<RandomResult>).value;

      // Lua reports the release it runs on (e.g. 504 for Lua 5.4)
      expect(value.luaVersion, LuaRuntime.luaVersion);

      // Random values should be within 1-1024
      expect(value.a, greaterThanOrEqualTo(1));
      expect(value.a, lessThanOrEqualTo(1024));
      expect(value.b, greaterThanOrEqualTo(1));
      expect(value.b, lessThanOrEqualTo(1024));
    });
  });
}
