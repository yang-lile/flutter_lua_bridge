# 运行时 API

大多数应用用不到这一页。有了类型化契约（见[快速上手](getting-started.md)），在 Dart 里只需调用四样东西：`LuaRuntime.create()`、生成的
`registerXxx(...)` 和 `XxxClient.load(...)`，以及 `close()`。其余全部由代码生成。

本页讲契约覆盖不到的部分：不用生成器直接运行一段 Lua、契约无法描述的值（函数、`dynamic` 数据）、Lua 中的 Dart 对象、协程，以及对不一定会返回的脚本加以限制。只读你需要的那一节即可。

| 你想要 | 章节 |
| --- | --- |
| 运行一段 Lua 并读取结果 | [直接运行 Lua](#直接运行-lua) |
| 让 Lua 调用 Dart 函数，包括返回 `Future` 的函数 | [供 Lua 调用的 Dart 函数](#供-lua-调用的-dart-函数) |
| 让 `require("name")` 找到你的模块 | [模块](#模块) |
| 把 Dart 对象交给 Lua | [Lua 中的 Dart 对象](#lua-中的-dart-对象) |
| 驱动 Lua 协程，或提前释放某个值 | [协程与句柄](#协程与句柄) |
| 限制脚本能访问的东西或能用的内存 | [限制与沙箱](#限制与沙箱) |
| 运行慢脚本或不可信脚本而不卡住 UI | [后台 isolate](#后台-isolate) |
| 了解 Lua 值会变成哪种 Dart 类型，以及如何解读失败 | [值与错误](#值与错误) |

## 直接运行 Lua

```dart
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

final lua = LuaRuntime.create(); // LuaLibrary.safe by default
try {
  print(lua.eval('return 1 + 2'));              // 3: the first result
  print(lua.run('return 1, "two"'));            // [1, two]: every result

  lua['size'] = 3;                              // write a global
  final config = lua.eval('return { size = size, tags = { "a", "b" } }') as LuaTable;
  print(config.toDart());                       // {size: 3, tags: [a, b]}
  print(config['size']);                        // 3, read through the handle

  final add = lua.load('local a, b = ... return a + b');  // compile, run later
  print(add.call([2, 3]));                      // [5]
} finally {
  lua.close();
}
```

- `run` 返回全部结果，`eval` 返回第一个。`load` 把一段代码编译成
  `LuaFunction` 但不运行；它的 `environment` 参数用来替换这段代码看到的全局变量。
- `lua['name']` 读写全局变量；`lua.globals` 是全局表。
- `lua.table(contents)` 创建一张表，可以是空表，也可以从 `Map` 或 `List`
  创建。
- `LuaTable` 用 `[]`、`get` 和 `set` 读写（传 `raw: true` 跳过元方法），另有 `length`、`entries`、`sequence`、`metatable`，以及对应
  `t.f(...)` / `t:f(...)` 的 `call` / `callMethod`。
- `toDart()` 把表复制成普通的 `Map` 和 `List` 值。表里有函数、userdata
  或循环引用时会失败；这类表请通过句柄读取。
- `lua.describe(value)` 相当于 Lua 的 `tostring(value)`。

## 供 Lua 调用的 Dart 函数

```dart
lua['greet'] = lua.function((args) => 'hello ${args.first}');
print(lua.eval('return greet("lua")')); // hello lua

// Several results:
lua['divmod'] = lua.function((args) {
  final [a as int, b as int] = args;
  return LuaValues([a ~/ b, a % b]);
});
```

- 函数以 `List<Object?>` 接收 Lua 传来的参数，返回一个值；要返回多个值，就返回 `LuaValues`。
- Dart 异常会变成 Lua 错误。Lua 没有捕获它时，调用以 `LuaStatus.host`
  失败，原始错误在 `cause` 里。

### 异步 Dart 函数

交给 Lua 的 Dart 函数可以返回 `Future`。只要 Dart 以异步方式运行这段 Lua
代码，Lua 就把它当普通函数调用，并在不阻塞 isolate 的情况下等待结果：

```dart
lua['fetch'] = lua.function((args) async {
  await Future.delayed(const Duration(milliseconds: 10)); // a network call, say
  return 'body of ${args.single}';
});

final length = lua.load('''
  local body = fetch(...)            -- waits here; other Dart code keeps running
  return #body
''');

print(await length.callAsync(['/home'])); // [13]
```

- future 失败时，会在调用处抛出 Lua 错误，`pcall` 可以捕获。
- Dart 同步运行的 Lua 代码（`call`、`run`、`eval`）无法等待：Dart 函数会抛出一个说明这一点的错误。使用生成的契约时，把方法声明为返回
  `Future`；见[异步方法](codegen-guide.md#异步方法)。
- 只有 `callAsync` 运行的代码及其调用的 Lua 函数能够等待。由 Lua 自己创建的协程、被 C 函数调用的函数（`table.sort` 的比较函数、`string.gsub` 的替换函数），以及被 Dart 函数同步调用的 Lua，都无法等待；在这些地方
  Dart 函数同样会抛出错误。
- 某个调用等待期间，运行时仍然可用，其他调用可以穿插执行；它们共享同一套
  Lua 全局变量。
- `lua.interrupt()` 会让所有正在等待的调用立即以 `LuaStatus.interrupted`
  失败，`lua.close()` 则让它们以 `StateError` 失败。future 背后的工作不会被取消，只是结果被丢弃。

## 模块

在应用里，`require` 只能找到应用提供的模块，不会从文件读取任何东西。

```dart
lua.loadModule('formulas', source: formulasSource); // runs it; it must return a table
lua.run('local f = require("formulas") ...');
```

| 成员 | 作用 |
| --- | --- |
| `loadModule(name, source: ...)` | 运行一段返回表的 Lua 源码，并把它注册为模块。多个契约实现都要 `require` 的辅助模块也用它加载 |
| `setModule(name, value)` | 让 `require(name)` 返回 `value`；传 `null` 则移除 |
| `module(name)` | `require(name)` 会返回的值，或 `null` |
| `preload(name, loader)` | Lua 第一次 require `name` 时运行 `LuaFunction` `loader` |
| `addSearcher(searcher)` | 添加一个 `LuaFunction`，它把模块名转成加载器，或返回一个说明为何没找到的字符串 |

`ensureModule` 是给生成代码用的，生成代码用它加载自己的胶水模块；应用代码请用 `loadModule`。

## Lua 中的 Dart 对象

```dart
class Counter { int value = 0; }

final type = lua.createClass('Counter');                // the shared metatable
type['__index'] = lua.table({
  'increment': lua.function((args) {
    final counter = (args.first as LuaUserdata).object as Counter;
    return ++counter.value;
  }),
});
lua['counter'] = lua.wrap(Counter(), type);
print(lua.eval('counter:increment(); return counter:increment()')); // 2
```

- `createClass(name)` 创建同类对象共享的元表；像在 Lua 里那样往里填方法。
- `wrap(object, type)` 把对象作为 userdata 交给 Lua；在 Lua 回收这个
  userdata 之前，Dart 会一直持有该对象。`LuaUserdata.object` 可取回对象。

## 协程与句柄

表、函数、协程和 userdata 到了 Dart 里都是句柄：`LuaTable`、`LuaFunction`、`LuaThread` 和 `LuaUserdata`，它们都是 `LuaRef`。

```dart
final counter = lua.load('for i = 1, 3 do coroutine.yield(i) end return "done"');
final thread = counter.coroutine();
while (!thread.isDead) {
  print(thread.resume()); // [1], [2], [3], then [done]
}
```

- `LuaFunction.coroutine()` 创建一个 `LuaThread`；`resume` 返回它 yield
  或 return 的值，`status` 和 `isDead` 告诉你是哪一种，`close` 关闭一个挂起的协程。
- 句柄在被 Dart 回收之前，会让对应的 Lua 值一直存活。调用 `release()`
  可以让 Lua 更早回收它，比如在会创建大量句柄的循环里。`sameAs` 比较两个句柄。
- 句柄属于它的运行时：`close()` 之后再使用会抛出 `StateError`，传给另一个运行时也是错误。
- `LuaFunction.dump()` 返回二进制代码块；`load` 只有在
  `allowBinary: true` 时才接受它。不要加载不是你自己生成的字节码：它可能让进程崩溃。加载源码文本始终是安全的。

## 限制与沙箱

```dart
final lua = LuaRuntime.create(
  libraries: LuaLibrary.safe | LuaLibrary.os, // add what the script needs
  memoryLimit: 16 << 20,                       // bytes; 0 means unlimited
);
```

- 默认的 `LuaLibrary.safe` 不包含 `io`、`os`、`debug` 和原生模块加载，所以脚本只能接触到你给它的东西。组合这些标志（`base`、`coroutine`、`table`、`string`、`math`、`utf8`、`require`、`io`、`os`、`debug`、`package`）可以开放更多；`all` 全部开放，`none` 全不开放。
- `memoryLimit` 也可以之后再设置；`memoryUsed` 报告当前用量。超出上限时调用以 `LuaStatus.memory` 失败。`collectGarbage()` 执行一次完整回收。
- `interrupt()` 以 `LuaStatus.interrupted` 停止正在运行的 Lua 代码。Lua 运行时会阻塞 isolate，所以只能在 Lua 调用的 Dart 函数里调用它。要从外部停止脚本，请在 `LuaWorker` 里运行它（见下一节）。
- `LuaRuntime.luaVersion`（`504`）和 `LuaRuntime.luaRelease`
  （`Lua 5.4.9`）说明应用构建时用的是哪个 Lua。

## 后台 isolate

`LuaRuntime` 在创建它的 isolate 上运行 Lua，通常是 UI isolate。`LuaWorker` 是一个持有一个 `LuaRuntime` 的 isolate，以消息的形式把调用转给它；在它的 `setup` 里你拿到的就是那个运行时，运行时能做的事都能做。

| | `LuaRuntime` | `LuaWorker` |
| --- | --- | --- |
| Lua 运行在 | 调用方所在的 isolate（通常是 UI isolate） | 后台 isolate |
| 一次调用 | 同步，约一微秒 | 一个 `Future`，往返各一条消息 |
| Lua 运行期间 | 调用方等待：慢脚本会卡住 UI | 调用方继续执行 |
| 永不返回的脚本 | 永久阻塞 isolate | 由 `timeout` 或 `interrupt()` 停止 |
| 能传递的内容 | 值和句柄（`LuaTable`、`LuaFunction`） | 只有普通数据 |
| 生成的客户端 | `BattleApiClient(runtime: lua)` | 在 `setup` 里创建；见下文 |

随应用发布、很快返回的 Lua 用 `LuaRuntime`，这也是常见情况：游戏规则、公式、配置、界面。耗时长的 Lua，或者应用没和它一起测试过、因而不能指望它一定返回的 Lua（来自服务器或用户的脚本），用 `LuaWorker`。这里的「不可信」指的是卡死和浪费内存。两者的沙箱（`LuaLibrary.safe`）相同，worker 在沙箱之外并不构成额外的安全边界。

```dart
// Runs in the worker isolate: a top-level or static function.
void loadRules(LuaRuntime lua) {
  lua.loadModule('rules', source: rulesSource);
  lua.run('rules = require("rules")');
}

final worker = await LuaWorker.spawn(setup: loadRules, memoryLimit: 32 << 20);
try {
  final results = await worker.call(
    'rules.score',
    [board],
    timeout: const Duration(milliseconds: 200),
  );
  print(results.first);
} on LuaBridgeException catch (e) {
  // LuaStatus.interrupted when the timeout stopped it.
} finally {
  await worker.close();
}
```

- 调用按顺序逐个执行。
- `run` 和 `call` 的参数和返回值都是普通数据（`null`、`bool`、`int`、`double`、`String`、`Uint8List`、`List`、`Map`）；返回的表会变成 `List`
  或 `Map`。句柄不能离开 worker。
- `timeout` 和 `interrupt()` 停止当前调用；Lua 每 1000 条虚拟机指令检查一次，所以 Lua 正在调用的 Dart 函数会先执行完。
- Lua 可以调用 setup 中的异步 Dart 函数并等待它们；当前调用结束后才开始下一个。等待时间计入 `timeout`，正在等待的调用会被立即停止。
- 错误以 `LuaBridgeException` 的形式到达；worker 中抛出的 Dart 错误会以其 `toString()` 放在 `cause` 里。
- 开销小的调用留在普通 `LuaRuntime` 上：每次 worker 调用都要付出一次消息往返的代价。
- 生成的客户端接收的是 `LuaRuntime`，所以要在 `setup` 里创建它，再暴露一个
  Dart 函数给 `call` 用。示例中的
  [`typed_worker.dart`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/examples/flutter_lua_bridge_example/lib/chapters/typed_worker.dart)
  可作参考：在调用方 isolate 上得到类型化的参数和结果，并带着状态拿到客户端的失败。简而言之：在 worker 内捕获 `LuaBridgeException`，把它作为值返回（如果经由 Dart 函数抛出，它会以 `LuaStatus.host` 到达，真正的失败只剩文本）；超时仍以 `LuaStatus.interrupted` 到达；这些都要按方法手写，所以只包装少数几个需要 worker 的粗粒度调用，而不是整个契约。
- `close()` 释放 isolate 及其 Lua 状态；用完就调用，比如在 `dispose` 里。忘了调用也不致命：空闲的 worker 不会让程序一直运行，没有引用的 worker
  会在被垃圾回收时关闭。

## 值与错误

| Lua | Dart |
| --- | --- |
| `nil`、`boolean` | `null`、`bool` |
| integer、float | `int`、`double` |
| string | `String`（Dart 的 `Uint8List` 参数也会变成 Lua 字符串） |
| table、function、coroutine、userdata | `LuaTable`、`LuaFunction`、`LuaThread`、`LuaUserdata` |

传给 Lua 的 Dart `Map` 或 `List` 会被复制成一张新表。

所有失败都是 `LuaBridgeException`；脚本做什么都不会让进程崩溃。它的
`status` 说明该由谁来修改：

| `status` | 要修的地方 | 查看 |
| --- | --- | --- |
| `syntax`、`runtime`、`handler` | Lua 脚本 | `message`、`traceback` |
| `type` | Lua 脚本或契约（`LuaTypeException`） | `path`、`expected`、`actual` |
| `host` | Lua 调用的 Dart 函数 | `cause`、`causeStackTrace` |
| `memory`、`interrupted` | 应用设置的限制 | |
| `argument`、`bridge` | 调用桥接层的 Dart 代码 | `message` |
