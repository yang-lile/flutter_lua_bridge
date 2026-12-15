# flutter_lua_bridge_ui

基于 [`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge)，用 Lua 构建 Flutter widget 树。Lua 脚本读起来就像把圆括号换成花括号的
Flutter 代码；状态是响应式的：一次事件之后，只有读过已变化值的组件才会在 Lua 中重新渲染、传到 Dart 并在 Flutter 中重建。

本包只依赖 `package:flutter/widgets.dart`。Material 和 Cupertino 组件由
[`flutter_lua_bridge_ui_material`](ui-material.md)
和
[`flutter_lua_bridge_ui_cupertino`](ui-cupertino.md)
提供，注册方式与应用自己的 widget 相同，所以只用核心包的应用不会把它们引进来。要通过网络下发脚本，见
[`flutter_lua_bridge_remote`](remote.md)。

> **实验性包。** 本包探索用 Lua 编写 Flutter UI。它没有发布到 pub.dev，可能随时变更或移除而不另行通知，不建议用于生产环境。

## 安装

本包没有发布到 pub.dev。从本仓库依赖它，并以同样方式覆盖它所依赖的本仓库中的其他包：

```yaml
dependencies:
  flutter_lua_bridge_ui:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui
```

## 用法

```dart
final lua = LuaRuntime.create(memoryLimit: 16 << 20);

LuaView(
  runtime: lua,
  source: luaSource, // from an asset, a file or the network
  libraries: [coreLibrary(icons: {'add': Icons.add})],
  store: store,           // optional LuaStore, mirrored both ways
  controller: controller, // optional LuaViewController
  fallback: (context, error) => const Text('Unavailable'),
)
```

```lua
-- setup runs once per instance and returns the render function.
local TodoItem = ui.component(function(props)
  local local_state = ui.state { pressed = false }
  return function(props)
    return GestureDetector {
      onTap = function() props.todo.done = not props.todo.done end,
      child = Padding {
        padding = EdgeInsets.symmetric { horizontal = 16, vertical = 8 },
        child = Text {
          (props.todo.done and "✓ " or "") .. props.todo.title,
          style = TextStyle { fontWeight = FontWeight.w500 },
        },
      },
    }
  end
end)

return App {
  store = { todos = { { title = "Write the docs", done = false } } },
  methods = {
    add = function(store, title) table.insert(store.todos, { title = title, done = false }) end,
  },
  view = function(store, props)
    return ListView.builder {
      itemCount = #store.todos,
      itemBuilder = function(context, index)
        return TodoItem { key = index, todo = store.todos[index + 1] }
      end,
    }
  end,
}
```

## 编写视图

`LuaView` 把 widget、值类型和 `App` 安装为全局变量，并提供 `ui`
存放下面这些辅助函数。

- **Widget** 接收一个表：`Column { mainAxisAlignment = ..., children = {...} }`。参数沿用 Flutter 的名字。数组项只对应 Flutter 的位置参数（`Text { "hi" }`、`Icon { Icons.add }`、`Image.network { url }`）；子节点一律写成 `child = ...` 或 `children = {...}`。命名构造函数是字段：`ListView.builder {...}`、`SizedBox.shrink {}`。`key` 即 widget 的 key。
- **值**的写法与 Flutter 一致：`EdgeInsets.all(8)`、`EdgeInsets.symmetric { horizontal = 16 }`、`BorderRadius.circular(8)`、`Color(0xFF2196F3)`、`Color.fromARGB(255, 0, 0, 0)`、`Alignment.center`、`Offset(0, 2)`、`BoxDecoration {...}`、`TextStyle {...}`、`Duration { milliseconds = 300 }`、`NetworkImage(url)`。枚举是由名字组成的表（`MainAxisAlignment.spaceBetween`、`FontWeight.w600`）；拼错成员会报错。`end` 是 Lua 关键字：写成 `CrossAxisAlignment["end"]` 或
  `CrossAxisAlignment.end_`。
- **事件。** 函数类型的参数就是事件处理函数，接收 Flutter 回调的参数（`onChanged = function(value) ... end`）。
- **Builder。** 名字以 `builder`/`Builder` 结尾的函数参数，会在 Flutter
  需要该 widget 时被调用，`BuildContext` 位置传 `nil`，其余为 Flutter 的参数（`itemBuilder = function(context, index)`，从 0 开始）。每次输出都是一个独立的组件实例：它读过的状态变化时单独重新渲染，Flutter 销毁它时
  Lua 也随之释放。
- **组件。** `ui.component(setup)`。实例只在它读过的响应式状态变化，或父组件传入的 props 逐字段比较有差异时才重新渲染。否则 Lua 只发送一个引用，Flutter 跳过该实例。
- **状态。** setup 里的 `ui.state{}`，以及应用的 `store`。两者都是响应式代理：读取按组件和键跟踪，写入会让读过的组件重新渲染。`table.insert`、`#t`、`ipairs` 和 `pairs` 都能作用于它们；`ui.pairs` 在每个 Lua 版本上都可用，`ui.raw` 返回普通表。状态里只放数据（store 中不要放函数）。
- **Store 同步。** Lua 对 store 的写入会随渲染它们的那次更新一起到达
  Dart 的 `LuaStore`；`store.set(path, value)` 写入 Lua；`store.watch(path)` 是一个 `ValueListenable`。Dart 路径中的列表下标从 0 开始。
- **方法。** `controller.call('add', 'Ship')` 运行 `methods.add(store, args)`
  并渲染发生变化的部分。
- **Dart 函数。** Lua 通过库的 `functions` 调用 Dart（见下文）。事件处理函数和方法以 Lua 协程运行，所以 Dart 函数返回 `Future` 时，处理函数会等待它并拿着结果继续：`local result = Navigator.pushNamed("/edit")`
  读起来就像 `await`。失败的 `Future` 会在调用处变成 Lua 错误（用 `pcall`
  捕获）。在渲染过程中调用时，`Future` 结果为 `nil`。只有库的 `functions`
  会这样等待：核心运行时里返回 `Future` 的 `lua.function` 在处理函数中会抛出错误。

每次事件、方法调用或 store 写入都是一次同步的 Lua 调用，只返回发生变化的组件；每个组件实例都是一个 `LuaComponentWidget`，拥有自己的 listenable。

## 库

Lua 中 widget 的名字是 `library.Widget`。`coreLibrary` 注册了 `Align`、`AspectRatio`、`Center`、`ClipRRect`、`ColoredBox`、`Column`、`Container`、`DecoratedBox`、`DefaultTextStyle`、`Expanded`、`Flexible`、`GestureDetector`、`Icon`、`Image`（以及 `.asset`、`.network`）、`ListView`
（以及 `.builder`、`.separated`）、`Opacity`、`Padding`、`Positioned`、`Row`、`SafeArea`、`SingleChildScrollView`、`SizedBox`（以及 `.expand`、`.shrink`）、`Spacer`、`Stack`、`Text` 和 `Wrap`。

一个 widget 只有被某个已注册的 builder 引用才会进入应用，因此 Dart 的
tree shaker 恰好保留已注册的部分。图标按名字注册、使用常量 `IconData`，所以图标字体的 tree shaker 依然有效（不需要 `--no-tree-shake-icons`）。

应用自己的 widget 由一个名字、若干 builder 以及可选的 Lua 构造函数组成：

```dart
final app = LuaWidgetLibrary(
  name: 'app',
  widgets: {
    'Avatar': (context, args) => Avatar(
      url: args.v<String>(['url']),
      onTap: args.voidHandler(['onTap']),
    ),
    'Rating': (context, args) => Rating(
      value: args.v<int>(['value']) ?? 0,
      onChanged: args.handler(['onChanged'],
          (trigger) => (int value) => trigger([value])),
    ),
  },
  luaModules: {
    'app.widgets': 'return require("flb.ui").library("app", { "Avatar", "Rating" })',
  },
  luaGlobals: 'app.widgets', // its table becomes globals: Avatar {...}
);
```

库还可以向 Lua 提供 Dart 函数。每个函数接收发起调用的 `LuaView` 的
`BuildContext`，以及以普通数据形式传入的 Lua 参数；返回值交回 Lua，返回 `Future` 则让发起调用的处理函数等待：

```dart
final api = LuaWidgetLibrary(
  name: 'app',
  widgets: const {},
  functions: {
    'Api.fetchUser': (context, args) => repository.user(args[0]! as int),
    'Api.toast': (context, args) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${args[0]}')));
      return null;
    },
  },
  luaModules: {
    'app.api': 'return require("flb.ui").functions("app", { "Api.fetchUser", "Api.toast" })',
  },
  luaGlobals: 'app.api',
);
```

```lua
onPressed = function()
  store.loading = true
  local user = Api.fetchUser(42)   -- waits for the Future
  store.name, store.loading = user.name, false
  Api.toast("Loaded " .. user.name)
end,
```

`coreLibrary` 提供 `Navigator` 系列函数，写法与 Flutter 的静态方法相同，只是去掉了 `BuildContext`：`Navigator.pushNamed(name, { arguments
= ... })` 返回路由的结果，还有 `Navigator.pushReplacementNamed(name,
{ arguments = ..., result = ... })`、`Navigator.pop(result)`、`Navigator.maybePop(result)` 和 `Navigator.canPop()`。用 `onGenerateRoute`
为每个路由构建一个 `LuaView`，各自使用独立的 `LuaRuntime` 并以
`settings.arguments` 作为 props，这样每个页面都是独立的 Lua 实例，结果通过 `pop` 传递：

```lua
-- In the list screen:
local picked = Navigator.pushNamed("/color", { arguments = { current = store.color } })
if picked then store.color = picked end
-- In the /color screen:
onTap = function() Navigator.pop(Colors.red.value) end
```

`examples/flutter_lua_bridge_example` 的第 6 章（`lua/src/ui/`、`lib/ui/gallery.dart`）运行了这些路由以及 Material 和 Cupertino 组件，第 7 章演示远程下发包。

`LuaWidgetArgs` 按键路径读取参数，与 `package:rfw` 中的 `DataSource` 类似：`args.v<double>(['style', 'fontSize'])`、`args.childList(['children'])`、`args.indexedBuilder(['itemBuilder'])`。`LuaDecoders` 把 Lua 值转换为颜色、edge insets、对齐方式、圆角、装饰、渐变、文本样式、枚举、时长和图片。`LuaControlledText` 为文本由 Lua 控制的输入框维护一个
`TextEditingController`。

## Teal

`lua/types/flb/ui.d.tl` 声明了这个模块，每个 widget 都有一个参数 record；`lua/types/flb/ui/prelude.d.tl` 声明它的全局变量。把本包的 `lua/types` 和
`lua` 加入 `tlconfig.lua` 的 `include_dir`，Teal 脚本以
`local ui = require("flb.ui.prelude")` 开头：拼错的参数、枚举值和回调类型都会成为类型错误。`App` 对 store 是泛型的，所以
`view = function(s: Store, props: ui.Props): ui.Node` 会把 store 的类型定为你的 record。

## 性能

macOS profile 构建，一个含 N 项、每项 6 个节点的列表，测量一次交互在 UI
线程上的耗时（Lua、复制、构建 widget，再加上该帧的 build 和 layout），取 10 次的中位数：

| 项数 | 整棵树渲染 | 1 项变化，`Column` | 1 项，`ListView` | 1 项，`ListView.builder` | 根组件重新渲染，`ListView.builder` |
| --- | --- | --- | --- | --- | --- |
| 200 | 8.9 ms | 3.0–5.1 ms | 0.9–1.3 ms | 0.8–1.2 ms | 1.3–1.9 ms |
| 1000 | 58.7 ms | 4.5–5.9 ms | 0.5–0.7 ms | 0.9–1.0 ms | 2.1–2.3 ms |

单项变化时 Lua 侧的耗时无论列表多大都保持在 0.02–0.03 ms。用 `Column`
时增长的是 Flutter 对每个子节点的布局；`ListView` 只布局可见的子节点，`ListView.builder` 还只构建可见的那些。在 `package:rfw` 中替换整个库，1000 个这样的项大约要 100 ms。表中数据来自基准测试的一次 profile 构建，该基准测试现在是仓库里的 `benchmarks/benchmark/ui_benchmark.dart`，它用
`flutter test` 测量相同的场景并与基线比较。

Lua 在创建运行时的那个 isolate 上同步运行。对不信任的代码，给运行时设置内存上限和[时间上限](../runtime-api.md#限制与沙箱)，并且不要在事件处理函数里做耗时的工作。
