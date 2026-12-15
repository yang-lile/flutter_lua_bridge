# 代码生成器参考

这里是包 README 没有写到的 `flutter_lua_bridge_codegen` 细节。其背后的设计见
[`codegen-design.md`](https://yang-lile.github.io/flutter_lua_bridge/codegen-design.html)。

## 生成的 Dart 代码

对于 `@LuaApi(module: 'battle') abstract class BattleApi`，part 文件中包含
`BattleApiClient`：

- `BattleApiClient(runtime: lua)` 绑定一个已加载的模块。
- `BattleApiClient.load(runtime: lua, source: text)` 先加载模块再绑定。
- 客户端 `implements BattleApi`：每个方法都返回声明的类型，调用失败时抛出 `LuaBridgeException`（见下一节）。

它还包含以契约文件命名的 `const battleContractFingerprint`：对 Lua 脚本能看到的契约内容（模块、Lua 名称和类型）计算出的哈希。桥接层自己从不比较它；用法见[版本管理](dynamic-lua.md#版本管理)。

客户端属于创建它时传入的 `LuaRuntime`，因此也属于该运行时所在的
isolate。要在后台 isolate 上调用契约，就在 `LuaWorker` 里创建客户端；见[后台 isolate](runtime-api.md#后台-isolate)。

对于 `@DartApi(module: 'host') abstract class HostApi`，它包含
`registerHostApi(HostApi? api, {required LuaRuntime runtime})`；传 `null`
即可取消注册。Lua 通过 `bridge.getHostApi()` 拿到实现。

## 失败

所有失败都是 `LuaBridgeException`。它的 `status` 说明该由谁来改：

| `status` | 含义 | 查看 |
| --- | --- | --- |
| `syntax`、`runtime`、`handler` | Lua 脚本有错 | `message` 和 `traceback`（Lua 调用栈） |
| `type` | 某个值与契约不符；异常是 `LuaTypeException` | `path`（`BattleApi.damage.result.amount`）、`expected`、`actual` |
| `host` | Lua 调用的某个 Dart 函数抛出了异常 | `cause`、`causeStackTrace` |
| `memory`、`interrupted` | 触及了应用设置的限制 | 相应的限制 |
| `argument`、`bridge` | 调用桥接层的 Dart 代码有错 | `message` |

```dart
try {
  return battle.damage(attacker, defender);
} on LuaTypeException catch (error) {
  log('${error.path}: expected ${error.expected}, got ${error.actual}');
} on LuaBridgeException catch (error) {
  log('${error.status.name}: ${error.message}\n${error.traceback}');
}
```

`toString()` 以 `LuaBridgeException (<status>):` 开头，并包含 traceback。加载模块时抛出的也是同样的异常：语法错误、模块运行时抛出的错误，或
“BattleApi.damage is missing”。

## 契约规则

数据类就是你自己的类：只有一个未命名构造函数，其参数全部是 required
（可空参数也一样），且每个参数都初始化一个同名的 final 字段。支持的类型有 `bool`、`int`、`double`、`String`、`Uint8List`、简单枚举、数据类、`List<T>`、`Map<String, T>` 以及它们的可空形式。`Uint8List` 是存放这些字节的 Lua 字符串（Teal 里是 `string`）：用于 `string.pack` 的结果这类 `String` 装不下的二进制数据。不受支持的契约会让构建失败，并给出指向该声明的信息。

API 可以实现普通的抽象接口，并继承其中的方法。生成的客户端也会实现这些接口，因此使用 API 的代码可以只依赖这个普通接口，也可以用 Dart 实现替代 Lua 实现：

```dart
abstract interface class BattleFormulas {
  Damage physicalDamage(Fighter attacker, Fighter defender, double multiplier, Roll roll);
}

@LuaApi(module: 'formulas')
abstract class FormulasApi implements BattleFormulas {}

class DartFormulas implements BattleFormulas { ... }  // same interface, no Lua
```

接口必须是抽象的，不能带类型参数、`@LuaApi`/`@DartApi` 注解，也不能有抽象实例方法以外的成员；`extends` 和 mixin 都会被拒绝。

## 异步方法

当某个步骤需要时间（网络请求、数据库、对话框）时，方法可以返回
`Future<T>`（或 `Future<void>`）。Lua 对此毫无感知；Lua 里没有回调，也没有 `await`。

```dart
@DartApi(module: 'host')
abstract class HostApi {
  Future<Profile> loadProfile(String id);    // implemented with async/await
}

@LuaApi(module: 'quests')
abstract class QuestApi {
  Future<Reward> complete(String questId);   // may wait for HostApi
}
```

```lua
complete = function(questId: string): bridge.Reward
  local profile = host.loadProfile("me")      -- a plain call in Lua
  return { gold = profile.level * 10 }
end,
```

```dart
final reward = await quests.complete('q1');   // Future<Reward>
```

- 异步的 `@DartApi` 方法就是普通的 `async` Dart 方法。在它的 future 完成之前，等待它的那个 Lua 调用会暂停；future 失败会在该调用处抛出错误。如果 Lua 没有捕获它，启动这段 Lua 代码的 Dart 调用会抛出
  `LuaBridgeException`，`status: LuaStatus.host`，原始错误在 `cause` 中。
- 异步的 `@LuaApi` 方法返回 `Future<T>`，它以同样的异常完成。只有这类方法可以等待：如果一个同步方法的 Lua 代码调用了异步 Dart 方法，会以
  “a Future to Lua code that Dart runs synchronously” 失败，所以凡是可能等待的方法，都要声明为返回 `Future`。
- Lua 可以在方法本身的代码及其调用的 Lua 函数中等待。它不能在自己创建的协程（`coroutine.wrap`）中等待，也不能在被 C 函数调用的函数中等待，比如
  `table.sort` 的比较函数或 `string.gsub` 的替换函数：调用会以
  “where Lua cannot wait for it” 失败。请在这之前或之后调用异步方法。
- 调用等待期间，运行时仍然可用：其他同步或异步调用会穿插执行，就像任何
  Dart `async` 代码一样。它们共享同一个 Lua 状态，所以一个正在等待的方法可能看到另一个方法所做的修改。
- `LuaRuntime.interrupt()` 会让正在等待的调用失败（`LuaStatus.interrupted`），`close()` 则让它们以 `StateError` 失败。future 背后的 Dart 工作不会被取消，只是丢弃其结果。
- `Future` 只能作为方法的返回值；`Future?`、嵌套 future、`FutureOr` 和
  `Stream` 都会被拒绝。

## 选项

```yaml
targets:
  $default:
    builders:
      flutter_lua_bridge_codegen:bridge:
        options: &flb
          contracts: lib/bridge
          types: lua/types
          sources: lua/src
          output: assets/lua
      flutter_lua_bridge_codegen:teal_types:
        options: *flb
      flutter_lua_bridge_codegen:teal:
        options: *flb
```

三个构建器接受相同的选项，所以要给它们相同的值。`build_runner` 只读取默认 target 的 `sources` 下列出的目录，而 `lua/` 不在默认列表中；`init`
写出的 `build.yaml` 会把它加进去。

## `tlconfig.lua`

`tlconfig.lua` 放在包的根目录，其中的路径相对于它：Teal 语言服务器（VS Code 扩展使用的就是它）只从编辑器打开的文件夹读取 `tlconfig.lua`，并以此解析 `include_dir`。放在 `lua/` 子目录里就永远找不到，每个
`require("<name>_bridge")` 都会被报告为缺失。在包含多个包的仓库中，请打开包所在的文件夹，或在根目录加一个指向其中某个包的 `tlconfig.lua`。构建过程不读取它。

## 运行 Lua 侧

```sh
dart run flutter_lua_bridge_codegen:run                        # all entries under lua/test
dart run flutter_lua_bridge_codegen:run lua/test/cards_test.tl # one file
dart run flutter_lua_bridge_codegen:run lua/sandbox            # another directory
dart run flutter_lua_bridge_codegen:run main.tl -- a b         # `...` is "a", "b"
dart run flutter_lua_bridge_codegen:run --watch                # rerun on .tl/.lua changes
```

- 目标是目录时，运行其下所有 `main.tl|lua` 和 `*_test.tl|lua`。每个入口都有一个全新的 Lua 状态，无错误地返回即为通过；只要有入口失败，退出码就是 1。
- `require()` 先搜索入口自身所在目录，再搜索其上方最近的 `tlconfig.lua`
  中的 `include_dir` 和 `source_dir`。Teal 会像构建时一样做类型检查，traceback 指向 Teal 的行。
- 生成的 `<contract>_bridge` 胶水代码在 `.g.dart` 文件里，所以缺失的
  `*_bridge` 模块会被替换为桩：`bindXxx(t)` 原样返回 `t`，`getXxx()`
  返回一个表，由入口填入 Dart 函数的替身。调用未赋值的函数会抛出
  `<module>: Api.method is not stubbed`。

Dart 测试也可以使用同一个运行器：

```dart
import 'package:flutter_lua_bridge_codegen/lua_runner.dart';

final result = await LuaRunner().run('lua/test/cards_test.tl');
expect(result.passed, isTrue, reason: result.error);
```

## Teal

`lib/src/teal/tl.lua` 是未经修改的 Teal 0.24.8 编译器（MIT，见
`lib/src/teal/LICENSE`）。构建脚本无法加载 native assets，所以 Teal
构建器每次构建会启动一个 `teal_worker` 进程；该进程在应用选定的 Lua 版本上运行 `tl.lua`，并为该版本生成 Lua（Lua 5.4 及以上用 `gen_target` 5.4，否则用 5.3）。`require` 在 `lua/src` 和 `lua/types` 中解析。类型错误和语法错误会让构建失败，并给出文件、行号和列号。不使用 LuaRocks、Cyan 或系统自带的 Lua。

尚未实现：

- 在运行中的应用内编译 Teal。只发布编译好的 Lua。
- `Stream` 返回值。
