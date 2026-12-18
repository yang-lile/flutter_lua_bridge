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
| 查看脚本打印了什么 | [脚本的打印输出](#脚本的打印输出) |
| 从脚本里取出二进制数据 | [字节数据](#字节数据) |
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
- `toFloat64List()` 和 `toInt64List()` 把 `1..#table` 的值作为一整块数值复制出来，见[数值数组](#数值数组)。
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
  timeLimit: const Duration(milliseconds: 100), // per call; null means unlimited
);
```

- 默认的 `LuaLibrary.safe` 不包含 `io`、`os`、`debug` 和原生模块加载，所以脚本只能接触到你给它的东西。组合这些标志（`base`、`coroutine`、`table`、`string`、`math`、`utf8`、`require`、`io`、`os`、`debug`、`package`）可以开放更多；`all` 全部开放，`none` 全不开放。
- `memoryLimit` 也可以之后再设置；`memoryUsed` 报告当前用量。超出上限时调用以 `LuaStatus.memory` 失败。`collectGarbage()` 执行一次完整回收。

### 脚本的打印输出

Lua 自带的 `print` 写到进程的标准输出，在 Android 应用或 release 构建里没人看得到。运行时会把它转交给 Dart：

```dart
final lines = <String>[];
final lua = LuaRuntime.create(onPrint: lines.add);
lua.run('print("level", 3, true)');
print(lines); // [level\t3\ttrue]: one line per print, arguments joined with tabs

lua.onPrint = null; // back to Dart's print
```

- 不设置 `onPrint` 时，每一行交给 Dart 的 `print`，和应用自己的输出出现在同一处：`flutter run` 的控制台、logcat、Xcode。
- 设置 `onPrint` 可以把输出显示在应用里，或交给日志库；`(_) {}` 表示丢弃。它可以随时修改。
- 值的转换方式与 Lua 的 `print` 相同，包括 `__tostring` 和 `__name`。不是 UTF-8 的字节显示为 `\u{FFFD}`。
- `onPrint` 抛出的错误会报告给当前 `Zone`，不会让脚本失败。`io.write` 不会被重定向。
- 对于 `LuaWorker`，`LuaWorker.spawn(onPrint: ...)` 在创建它的 isolate 上收到这些行，见下一节。
- `timeLimit` 是一次进入 Lua 的调用最长能运行多久，也可以之后再设置。超过它的调用以 `LuaStatus.interrupted` 失败，消息为 `timed out after ...`；Lua 捕获不了这个失败，运行时之后照常可用。Lua 运行时会阻塞 isolate，所以在 UI isolate 上，它让死循环变成一个错误，而不是卡死的应用。
  - 每次 Dart 进入 Lua 时开始计时，Lua 调用的 Dart 函数也计入。调用等待 `Future` 的时间不计入，调用继续时重新计时。
  - 时间上限在脚本运行期间没有开销。在 Android、iOS、macOS 和 Linux 上，Lua 虚拟机内部不检查时钟：进程里有一个线程看着各个截止时间，到点时向运行脚本的线程发送 `SIGURG` 信号，由它停下脚本。在 Windows 上由 Lua 自己每 1000 条虚拟机指令检查一次，脚本的速度大约只有一半。
  - 正在执行的 Dart 函数或 Lua 标准库函数（比如一个很慢的 `string.find` 模式）要等它返回才会被停止。
  - 按应用承受得起的时间来定：每帧都运行的代码给几毫秒，只运行一次的脚本可以多给。
- `interrupt()` 以 `LuaStatus.interrupted` 停止正在运行的 Lua 代码。Lua 运行时会阻塞 isolate，所以只能在 Lua 调用的 Dart 函数里调用它。要随时从外部停止脚本，请在 `LuaWorker` 里运行它（见下一节）。
- `LuaRuntime.luaVersion`（`504`）和 `LuaRuntime.luaRelease`
  （`Lua 5.4.9`）说明应用构建时用的是哪个 Lua。

## 后台 isolate

`LuaRuntime` 在创建它的 isolate 上运行 Lua，通常是 UI isolate。`LuaWorker` 是一个持有一个 `LuaRuntime` 的 isolate，以消息的形式把调用转给它；在它的 `setup` 里你拿到的就是那个运行时，运行时能做的事都能做。

| | `LuaRuntime` | `LuaWorker` |
| --- | --- | --- |
| Lua 运行在 | 调用方所在的 isolate（通常是 UI isolate） | 后台 isolate |
| 一次调用 | 同步，约一微秒 | 一个 `Future`，往返各一条消息 |
| Lua 运行期间 | 调用方等待：慢脚本会卡住 UI | 调用方继续执行 |
| 永不返回的脚本 | 由 `timeLimit` 停止；没设置就永久阻塞 isolate | 由 `timeout` 或 `interrupt()` 停止 |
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
- 很长的数字数组整块返回更快：传入 `numbers: LuaWorkerNumbers.float64`（或 `int64`）后，调用返回的每个表都以 `Float64List`（`Int64List`）到达，读取方式与 `toFloat64List()` 相同；其中有表不是这样的数组时，调用以 `LuaStatus.argument` 失败。10000 个数字的调用大约只需七分之一的时间。
- `LuaWorker.spawn(onPrint: ...)` 在创建 worker 的 isolate 上、在它的 zone 里收到脚本打印的内容；一次调用打印的行先于它的结果到达。不设置时，这些行交给 worker isolate 里 Dart 的 `print`。
- `timeout` 和 `interrupt()` 在下一条 Lua 指令处停止当前调用，所以 Lua 正在调用的 Dart 函数会先执行完。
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
| string | `String`；字节不是合法 UTF-8 时为 `Uint8List`（见[字节数据](#字节数据)） |
| table、function、coroutine、userdata | `LuaTable`、`LuaFunction`、`LuaThread`、`LuaUserdata` |

传给 Lua 的 Dart `Map` 或 `List` 会被复制成一张新表。

### 字节数据

Lua 字符串是一段字节，脚本用它存放二进制数据：`string.pack` 的结果、哈希值、文件内容。字节是合法 UTF-8 时它在 Dart 里是 `String`，否则是 `Uint8List`，因此任何 Lua 字符串都能传过来。

```dart
// Lua to Dart: text is a String, anything else the bytes.
final packed = lua.eval('return string.pack("<i4d", 7, 0.5)');
final Uint8List bytes = luaBytes(packed); // also when it happens to be text
final data = ByteData.sublistView(bytes);
print(data.getInt32(0, Endian.little)); // 7

// Dart to Lua: a Uint8List is a Lua string.
lua['image'] = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
print(lua.eval('return #image')); // 4
```

- `luaBytes(value)` 给出 Lua 字符串的字节，不论它是以哪种形式到达的。凡是把值当作字节用的地方都应该调用它：哈希值的四个字节可能碰巧是合法 UTF-8，于是以 `String` 到达。
- 在契约里声明 `Uint8List`，生成的代码会替你做这件事；对应的 Teal 类型是 `string`。
- 传给 Lua 的 `Map` 或 `List` 里的 `Uint8List`，以及用 `toDart()` 读出的表里不是文本的字符串，遵循同样的规则。
- 0.4.1 及之前，不是 UTF-8 的 Lua 字符串会以 `Lua string is not valid UTF-8` 失败。现在用 `as String` 读取这种值的代码会改为抛出 Dart 的 `TypeError`；脚本可能返回两种形式时，先用 `is String` 判断。

#### 文本编码

Lua 字符串没有编码；Dart 的 `String` 是 UTF-16。桥把文本按 UTF-8 传递，其他内容一律不做转换：

| Lua 字符串里是 | Dart 收到 |
| --- | --- |
| 合法的 UTF-8，任意长度、任意码点（NUL、emoji、BOM、非字符） | 相同文本的 `String`；不做规范化，不丢任何内容 |
| 不合法的 UTF-8：被截断的序列（`("中文"):sub(1, 4)`）、超长编码、编码后的代理项（CESU-8）、超过 U+10FFFF 的值 | 字节相同的 `Uint8List` |
| UTF-16、UTF-32、GBK、Big5、Shift_JIS、EUC-KR、Latin-1 编码的文本 | `Uint8List`，除非这些字节碰巧是合法 UTF-8（纯 ASCII 文本一定是）；用对应编码的 codec 解码 `luaBytes(value)` |

- 从 Dart 出发，`String` 以 UTF-8 到达 Lua，`Uint8List` 逐字节到达。要给脚本其他编码的文本，在 Dart 里编码后传字节。
- 含有落单代理项的 Dart `String` 不是 Unicode 文本；该代理项以 U+FFFD 到达 Lua，与 `utf8.encode` 的写法一致。
- 在不论字节如何都必须显示成 `String` 的地方（错误信息、打印的一行），不是 UTF-8 的字节显示为 U+FFFD。
- Lua 源码是 UTF-8；源码开头的 BOM 会被跳过。
- 不是文本的表键，在 `toDart()` 返回的 Map 里是 `Uint8List` 键，它只与自身相等：通过遍历找到它。

### 数值数组

很长的数值数组（图表的点、信号的采样、脚本每帧绘制的顶点）会作为一整块传递，而不是逐个值传递：

```dart
// Dart to Lua: a typed list is an ordinary Lua table of numbers.
final prices = Float64List.fromList([101.5, 102.0, 99.75]);
final smooth = lua['smooth'] as LuaFunction; // function smooth(t) ... end
final result = smooth.call([prices]).single as LuaTable;

// Lua to Dart: the values at 1..#result in one block.
final Float64List smoothed = result.toFloat64List();
result.release();
```

- 只要是传给 Lua 的值（参数、字段、Dart 函数的返回值），`Float64List` 或 `Float32List` 会变成浮点数的表，整数的类型化列表（`Int64List`、`Int32List`、`Uint16List` 等）会变成整数的表。Lua 代码不需要任何特殊处理：它就是一张表。`Uint8List` 仍然是 Lua 字符串。
- `toFloat64List()` 会转换整数；`toInt64List()` 接受值为整数的浮点数（`2.0`）。遇到其他值，两者都以 `LuaStatus.argument` 失败，并且从不转换字符串。
- 对 1 万个数，从 Lua 取出的耗时约为 `toDart()` 的二十分之一，传给 Lua 的耗时约为 `List<double>` 的十分之一，并且不受「一次按值复制最多 100000 个值」的限制。
- 两个方向都是复制：任何一侧都看不到另一侧之后的修改。

所有失败都是 `LuaBridgeException`；脚本做什么都不会让进程崩溃。它的
`status` 说明该由谁来修改：

| `status` | 要修的地方 | 查看 |
| --- | --- | --- |
| `syntax`、`runtime`、`handler` | Lua 脚本 | `message`、`traceback` |
| `type` | Lua 脚本或契约（`LuaTypeException`） | `path`、`expected`、`actual` |
| `host` | Lua 调用的 Dart 函数 | `cause`、`causeStackTrace` |
| `memory`、`interrupted` | 应用设置的限制 | |
| `argument`、`bridge` | 调用桥接层的 Dart 代码 | `message` |

`source` 和 `line` 指出错误是在哪里抛出的，供编辑器或日志定位到脚本：

```dart
try {
  lua.run(source, name: '=config.lua');
} on LuaBridgeException catch (error) {
  // config.lua, 12: where to put the cursor in an editor.
  print('${error.source}:${error.line}: ${error.message}');
}
```

- `source` 是 Lua 在错误信息里对代码块的称呼：传给 `run`、`load` 或 `loadModule` 的 `name`；没有名字的代码则是 `[string "..."]` 或 `(chunk)`。建议给每个代码块一个以 `=` 开头的名字。
- 它们取自 Lua 加在错误信息开头的位置，语法错误也有这个位置，所以 `error(message, 2)` 指向调用者。Lua 没有加位置时（错误对象不是字符串、`error(message, 0)`、被中断或超时、Dart 函数失败），取的是当时正在执行的那一行；你自己的文字即使看起来像位置（`http://host:80: refused`），也不会被当成位置。
- 没有 Lua 代码在执行时两者都是 null，例如 Dart 传入了错误的参数。`LuaWorker` 会把它们一并带回。
