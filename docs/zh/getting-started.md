# 快速上手

本指南给一个 Flutter 应用加上一段用 Teal（带类型的 Lua）写的战斗公式。Dart 调用这个公式，公式再回调 Dart，两个方向都经过由同一份 Dart 契约生成的代码。

这是使用本库的推荐方式。不用契约直接运行 Lua 的做法见[运行时 API](runtime-api.md)；这里用不到。纯 Dart 包的用法也一样：指南里写 `flutter` 的地方换成 `dart`，并从文件而不是资源包读取 Lua。

```mermaid
flowchart TB
  contract["<b>契约</b>（你来写）<br/>lib/bridge/battle.dart"]
  subgraph dart["Dart 侧"]
    gdart["battle.g.dart<br/>BattleApiClient、registerHostApi、<br/>编解码、Lua 胶水代码"]
    service["<b>你的 Dart 代码</b><br/>lib/battle_service.dart"]
  end
  subgraph luaside["Lua 侧"]
    dtl["lua/types/battle_bridge.d.tl<br/>契约的 Teal 类型"]
    impl["<b>你的 Teal 代码</b><br/>lua/src/battle.tl"]
    lua["assets/lua/battle.lua<br/>普通 Lua"]
  end
  runtime["应用里的一个 LuaRuntime"]
  contract -- "生成" --> gdart
  contract -- "生成" --> dtl
  gdart -- "被它使用" --> service
  dtl -- "require" --> impl
  impl -- "类型检查、编译" --> lua
  service -- "BattleApiClient.load" --> runtime
  lua -- "作为资源" --> runtime
  classDef generated stroke-dasharray: 5 5
  class gdart,dtl,lua generated
```

加粗的是你写的，虚线框由 `build_runner` 在每次保存时生成。应用里只带生成的 Dart 和 `assets/lua/`；Teal 类型、生成器和 `lua/src` 只留在开发机上。

步骤：

1. **准备**：安装包，运行 `init`。
2. **编写契约**（Dart）。
3. **生成代码**：让 `build_runner watch` 一直运行。
4. **用 Teal 实现。**
5. **从 Dart 调用。**
6. **运行。**

脱离应用测试 Lua 侧是可选的，放在[步骤之后](#可选测试-lua-侧)。

## 1. 准备

你需要：

- **Flutter 3.47 或更高版本。** 版本更旧时，`flutter pub add` 会悄悄安装一个旧的 0.1.x 版本，本指南并不描述那个版本。
- **Android、iOS、macOS、Linux 或 Windows。** 不支持 Web。
- **Flutter 在这些平台上本来就用的 C 工具链**（Xcode、Android NDK、clang 或 gcc、Visual Studio）。构建钩子用它编译 Lua；如果失败，见[问题排查](troubleshooting.md)。

```sh
flutter pub add flutter_lua_bridge
flutter pub add dev:build_runner dev:flutter_lua_bridge_codegen
dart run flutter_lua_bridge_codegen:init
```

`init` 会创建 `lib/bridge/`、`lua/src/`、`lua/test/`、`lua/types/` 和
`assets/lua/`，一个让 `build_runner` 能读取 `lua/` 的 `build.yaml`，以及一个供编辑器里的 Teal 使用的 `tlconfig.lua`。它从不覆盖已有文件，结束时会列出留给你做的事。这里要做的是在 `pubspec.yaml` 中发布编译好的 Lua：

```yaml
flutter:
  assets:
    - assets/lua/
```

*可选*：给编辑器装一个 Teal 扩展（VS Code 中的 “Teal Language Support”），输入时就能看到类型错误。

## 2. 编写契约

`lib/bridge/battle.dart`：

```dart
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

part 'battle.g.dart';

/// A data class: Lua sees a table with these fields.
class Fighter {
  const Fighter({required this.name, required this.attack, required this.defense});
  final String name;
  final int attack;
  final int defense;
}

/// Implemented in Lua, called from Dart.
@LuaApi(module: 'battle')
abstract class BattleApi {
  int damage(Fighter attacker, Fighter defender);
}

/// Implemented in Dart, called from Lua.
@DartApi(module: 'host')
abstract class HostApi {
  void log(String message);
}
```

契约可以使用 `bool`、`int`、`double`、`String`、枚举、像 `Fighter`
这样的数据类、`List<T>`、`Map<String, T>`、它们的可空形式，以及
`Future<T>` 返回值。其他类型都会让构建失败，并给出指向该声明的信息。具体规则见[代码生成器参考](codegen-guide.md#契约规则)。

## 3. 生成代码

```sh
dart run build_runner watch
```

让它一直运行：每次保存契约或 `lua/src` 下的文件时都会重新生成。它会写出
`lib/bridge/battle.g.dart`（Dart 客户端和 Lua 胶水代码）和
`lua/types/battle_bridge.d.tl`（契约的 Teal 类型）。不要编辑它们，像其他生成的 Dart 文件一样提交它们即可。

## 4. 用 Teal 实现

`lua/src/battle.tl`：

```lua
local bridge = require("battle_bridge")
local host = bridge.getHostApi()

local implementation: bridge.BattleApi = {
  damage = function(attacker: bridge.Fighter, defender: bridge.Fighter): integer
    local result = math.max(0, attacker.attack - defender.defense)
    host.log(attacker.name .. " hits " .. defender.name .. " for " .. result)
    return result
  end,
}

return bridge.bindBattleApi(implementation)
```

- `require("battle_bridge")` 是生成的胶水代码；`bridge.Fighter` 和
  `bridge.BattleApi` 是契约中的类型。
- `bridge.getHostApi()` 是 Dart 侧，在第 5 步注册。
- `bindBattleApi` 在模块加载时检查每个方法是否都在：缺少的方法会按名字报出来。

构建时会对照契约对这个文件做类型检查，并写出 `assets/lua/battle.lua`。类型错误会让构建失败，并给出行号和列号。也可以用纯 Lua
（`lua/src/battle.lua`），只是没有这些检查。

## 5. 从 Dart 调用

`lib/battle_service.dart`：

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

import 'bridge/battle.dart';

class AppHost implements HostApi {
  @override
  void log(String message) => debugPrint('[lua] $message');
}

/// Owns one Lua runtime, for example for as long as a screen lives.
class BattleService {
  BattleService._(this._lua, this._battle);

  static Future<BattleService> start() async {
    final lua = LuaRuntime.create(); // sandboxed: no io, os or debug
    try {
      registerHostApi(AppHost(), runtime: lua); // before the Lua that uses it
      final battle = BattleApiClient.load(
        runtime: lua,
        source: await rootBundle.loadString('assets/lua/battle.lua'),
      );
      return BattleService._(lua, battle);
    } catch (_) {
      lua.close();
      rethrow;
    }
  }

  final LuaRuntime _lua;
  final BattleApiClient _battle;

  int damage(Fighter attacker, Fighter defender) =>
      _battle.damage(attacker, defender);

  void dispose() => _lua.close();
}
```

- `BattleApiClient` 实现了 `BattleApi`：调用是同步的，返回一个 `int`。
- 脚本出错永远不会让应用崩溃。调用或 `load` 会抛出 `LuaBridgeException`
  （见下表），所以 `start` 在加载失败时会关闭运行时。
- 运行时属于创建它的 isolate。在哪里用就在哪里创建，用完就关闭。

一次调用从 `damage` 到返回的过程：

```mermaid
sequenceDiagram
  participant S as BattleService<br/>（你的 Dart）
  participant C as BattleApiClient<br/>（生成的）
  participant L as battle.lua<br/>（你的 Teal）
  participant H as AppHost<br/>（你的 HostApi）
  S->>C: damage(knight, slime)
  C->>L: Fighter 对象转成 Lua 表
  L->>H: host.log("knight hits slime for 6")
  H-->>L: 返回
  L-->>C: 6
  C->>C: 检查结果是 int
  C-->>S: 6
  Note over C,S: Lua 出错或返回类型不对时，<br/>在这里抛出 LuaBridgeException
```

## 6. 运行

```sh
flutter run
```

构建钩子会为目标平台编译 Lua 5.4；每个平台的第一次构建会慢一些。`flutter test` 也会为你的本机做同样的事，所以测试里也能加载
`assets/lua/battle.lua`。release 包里发布的是运行时、生成的 Dart 和
`assets/lua/`，不包括代码生成器、Teal 或 `lua/src`。

## 可选：测试 Lua 侧

业务逻辑在 Lua 里测试更方便，不需要启动应用。

`lua/test/battle_test.tl`：

```lua
local bridge = require("battle_bridge")
bridge.getHostApi().log = function(_: string) end  -- a stand-in for Dart

local battle = require("battle")
local knight: bridge.Fighter = { name = "knight", attack = 10, defense = 3 }
local slime: bridge.Fighter = { name = "slime", attack = 2, defense = 4 }

assert(battle.damage(knight, slime) == 6)
assert(battle.damage(slime, knight) == 0)
```

```sh
dart run flutter_lua_bridge_codegen:run           # every *_test.tl under lua/test
dart run flutter_lua_bridge_codegen:run --watch   # again on every save
```

它运行在与应用相同的 Lua 上，不需要设备，也不需要 Flutter 构建：这是迭代业务逻辑最快的方式。一个入口只要无错误地返回就算通过。

## 日常开发

| 你改了 | 接下来 |
| --- | --- |
| `lua/src/` 中的 Lua | 运行 Lua 测试，然后 hot restart（hot reload 不会重新加载资源） |
| 契约 | 修复构建报告的问题：Teal 类型错误，以及 `AppHost` 和调用方中的 Dart 编译错误 |
| 辅助模块（`require("formulas")`） | 先用 `lua.loadModule('formulas', source: ...)` 加载它：在应用里，`require` 只能找到应用已加载的模块 |

调用失败时，先看异常的 `status`：

| `status` | 要修改的 | 查看 |
| --- | --- | --- |
| `syntax`、`runtime` | Lua 脚本 | `message`、`traceback` |
| `type` | 脚本或契约 | `LuaTypeException` 的 `path`、`expected`、`actual` |
| `host` | 你的 `@DartApi` 类 | `cause` |
| `memory`、`interrupted` | 应用设置的限制 | |

要构建 Lua 5.3 或 5.5 而不是 5.4，见[选择 Lua 源码](lua-source.md)。

## 下一步

- [代码生成器参考](codegen-guide.md)：全部契约规则、异步方法、`build.yaml` 选项、`run` 命令。
- [运行时 API](runtime-api.md)：`LuaRuntime` 在契约之外还能做什么，以及用于不能阻塞 UI 的脚本的 `LuaWorker`。
- [运行时加载 Lua](dynamic-lua.md)：从服务器下发脚本。
- [示例应用](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example)：九章内容，最后是一个卡牌对战游戏。
