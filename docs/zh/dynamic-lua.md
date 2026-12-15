# 运行时加载 Lua

> **技术探索**。本页展示这件事可以怎么做，但不保证它适合生产环境，也不保证应用商店允许；请先阅读[商店合规](store-compliance.md)。

应用加载模块时以文本形式读取 Lua，通常来自 `assets/lua/`。这些文本可以来自任何地方，包括服务器，从而无需发布商店新版本就能改变业务逻辑。本页基于[快速上手](getting-started.md)中的 `battle` 示例。

## 脚本能改什么

契约以及由它生成的 Lua 胶水代码都编译进了应用。下发的脚本替换的是契约的
**实现**，而不是契约本身。

| 下发的脚本可以改 | 需要发布应用新版本 |
| --- | --- |
| 每个 `@LuaApi` 方法的方法体：公式、规则、数据 | 新增、删除或重命名方法、参数或字段 |
| 它 require 的辅助模块（前提是应用会加载它们） | 修改类型 |
| 调用哪些已注册的 `@DartApi` 方法 | 新增 `@DartApi` 方法 |

## 脚本必须满足什么

| 下发的脚本必须 | 否则 |
| --- | --- |
| 是 Lua **源码**：构建写出的 `assets/lua/<module>.lua`，而不是字节码 | 加载失败 |
| 由与已安装应用**相同的契约**构建 | 视改动而定；见[版本管理](#版本管理) |
| 返回 `bridge.bindXxx(implementation)`，且包含**每个方法** | 加载失败："BattleApi.damage is missing" |
| 返回**契约类型**的值 | 那次调用抛出 `LuaTypeException`，带有该值的 `path` |
| 面向应用使用的 **Lua 版本**（除非应用另选，否则是 5.4） | 语法错误，或结果不同 |
| 只使用**沙箱**开放的东西（默认没有 `io`、`os`、`debug`） | "attempt to index a nil value (global 'io')" |
| 只 `require` **应用事先已加载**的模块 | "module 'formulas' not found" |
| 不超过**内存上限**，并且**及时返回** | `LuaStatus.memory`；运行时间超过运行时 `timeLimit` 的脚本以 `LuaStatus.interrupted` 失败。没有设置上限时，永不返回的脚本会阻塞 isolate，除非它运行在 [`LuaWorker`](runtime-api.md#后台-isolate) 里 |

桥接层会检查方法、类型和模块，其余的由你负责：用与目标应用版本相同的源码来构建和测试脚本。

```sh
git checkout <the app release>             # the same contract as the installed app
dart run flutter_lua_bridge_codegen:run    # Lua tests
dart run build_runner build                # type checks, writes assets/lua/
```

然后发布 `assets/lua/battle.lua`、它 require 的辅助模块，以及应用在加载前要检查的元数据（见下文）。

## 版本管理

生成器会把每个契约的指纹写进 `.g.dart` 文件：

```dart
const battleContractFingerprint = "ee0e677c3ce059db";
```

它是 Lua 所能看到的契约内容的哈希：模块、Lua 名称和类型。只在 Dart 侧重命名、调整顺序或修改注释都不会改变它。每个脚本都要连同它所针对的指纹一起发布，并且只要还有哪个指纹的应用仍在安装使用，就要继续为它发布。桥接层从不比较指纹，由应用自己决定。

旧脚本遇到新契约时的表现：

| 契约改动 | 旧脚本 |
| --- | --- |
| 新增 `@LuaApi` 方法 | 加载失败 |
| 删除 `@LuaApi` 方法 | 能加载；多出的函数被忽略 |
| Lua 返回的数据类新增必填字段 | 每个返回该类的调用都失败 |
| 新增可空字段，或给 Lua 接收的类新增字段 | 正常 |
| 修改类型 | 调用以 `LuaStatus.type` 失败 |
| 新增 `@DartApi` 方法 | 正常 |

要求指纹一致是最简单的规则，下文也采用它。它比实际需要的更严格：上表中「正常」的那些改动同样会改变指纹。

## 安全地替换脚本

用新脚本构建一个新的运行时，测试通过后再换上。永远不要重新加载应用正在使用的运行时：脚本如果中途失败，运行时就会处于替换了一半的状态。

```mermaid
flowchart TB
  fetch["获取一个版本<br/>元数据和 Lua 源码"]
  checks{{"契约指纹、Lua 版本、<br/>签名都对得上？"}}
  build["<b>fromSources</b><br/>新建运行时：加载模块，试调一次"]
  swap["换上它，关闭旧运行时，<br/>记为最近一次确认可用的版本"]
  keep["继续用当前脚本<br/>并上报原因"]
  fetch --> checks
  checks -- 是 --> build
  checks -- 否 --> keep
  build -- 加载并正常返回 --> swap
  build -- 抛出异常 --> keep
```

给指南中的 `BattleService` 加一个接收 Lua 源码的构造函数：

```dart
/// Loads [modules] (name to source) into a new runtime: the helpers, then
/// `battle`. Throws if one fails to load or the test call fails.
static BattleService fromSources(Map<String, String> modules) {
  final lua = LuaRuntime.create(memoryLimit: 16 << 20);
  try {
    registerHostApi(AppHost(), runtime: lua);
    for (final MapEntry(key: name, value: source) in modules.entries) {
      if (name != 'battle') lua.loadModule(name, source: source);
    }
    final battle = BattleApiClient.load(runtime: lua, source: modules['battle']!);
    // Types are checked per call, not at load: call once before use.
    const probe = Fighter(name: 'probe', attack: 5, defense: 1);
    battle.damage(probe, probe);
    return BattleService._(lua, battle);
  } catch (_) {
    lua.close();
    rethrow;
  }
}
```

然后，在应用更新脚本的地方：

```dart
Future<void> update() async {
  final release = await fetchRelease(); // your server: metadata and sources
  if (release.contract != battleContractFingerprint) return;     // built for this app?
  if (!LuaRuntime.luaRelease.startsWith('Lua ${release.luaLine}')) return;
  if (!verifySignature(release)) return;                         // really yours?

  final BattleService next;
  try {
    next = BattleService.fromSources(release.modules);
  } on Object catch (error) {
    reportRejectedScript(release, error);
    return;
  }
  final previous = current;
  current = next;
  previous.dispose();
  await storeLastKnownGood(release); // load it at the next start
}
```

启动时，如果最近一次确认可用的版本通过了同样的检查，就加载它；否则加载内置的 `assets/lua/`。

**对下发内容签名**。脚本运行时拥有你赋予运行时的全部能力：你开放的库，以及每个 `@DartApi` 方法。加载前，先校验一个签名，签名所用的密钥只有你的发布流程持有（例如 Ed25519）。HTTPS 保护的是传输过程，而不是服务器。

## 可能卡死的脚本

下发的脚本没有和这个应用的这个确切版本一起测试过，所以它可能死循环、耗时很长或占用大量内存。在 `LuaRuntime` 上，它运行期间会阻塞 UI。请改为在
`LuaWorker` 里运行，并设置 `timeout`：见[后台 isolate](runtime-api.md#后台-isolate)。生成的客户端可以在
worker 内工作；示例中的
[`typed_worker.dart`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/examples/flutter_lua_bridge_example/lib/chapters/typed_worker.dart)
展示了如何把它的值和失败传递出来。

## 下发的脚本失败时

在每个调用点决定应用此时该怎么做。所有失败都是 `LuaBridgeException`，类型错误会在返回它的那次调用处被捕获，绝不会流到应用的更深处：

```dart
int damage(Fighter attacker, Fighter defender) {
  try {
    return _battle.damage(attacker, defender);
  } on LuaBridgeException catch (error) {
    reportScriptFailure(error);
    return fallbackDamage(attacker, defender);
  }
}
```
