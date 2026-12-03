# flutter_lua_bridge_ui_material

为 [`flutter_lua_bridge_ui`](ui.md) 提供 Material 组件：一个面向 `package:material_ui` 的 widget 注册表，以及 `flb.ui.material` Lua
模块，让 Lua 脚本能像 Flutter 那样编写 Material 页面。

```dart
LuaView(
  runtime: lua,
  source: luaSource,
  libraries: [
    coreLibrary(icons: {'add': Icons.add, 'search': Icons.search}),
    materialLibrary(),
  ],
)
```

```lua
return App {
  store = { count = 0, dark = false },
  view = function(store)
    return Scaffold {
      appBar = AppBar { title = Text { "Counter" }, backgroundColor = Colors.indigo },
      body = ListView { children = {
        ListTile {
          title = Text { "Dark mode" },
          trailing = Switch {
            value = store.dark,
            onChanged = function(value) store.dark = value end,
          },
        },
        Card { color = Colors.amber.shade100, child = Text { "count " .. store.count } },
      } },
      floatingActionButton = FloatingActionButton {
        onPressed = function() store.count = store.count + 1 end,
        child = Icon { Icons.add },
      },
    }
  end,
}
```

> **实验性包。** 本包探索用 Lua 编写 Flutter UI。它没有发布到 pub.dev，可能随时变更或移除而不另行通知，不建议用于生产环境。

## 安装

本包没有发布到 pub.dev。从本仓库依赖它，并以同样方式覆盖它所依赖的本仓库中的其他包：

```yaml
dependencies:
  flutter_lua_bridge_ui_material:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui_material
```

## 组件

`AppBar`、`Card`、`Checkbox`、`Chip`、`CircularProgressIndicator`、`Divider`、`ElevatedButton`（以及 `.icon`）、`FilledButton`（以及 `.icon`、`.tonal`）、`FloatingActionButton`（以及 `.extended`）、`IconButton`（以及 `.filled`）、`InkWell`、`LinearProgressIndicator`、`ListTile`、`Material`、`OutlinedButton`（以及 `.icon`）、`Scaffold`、`Slider`、`Switch`、`TextButton`
（以及 `.icon`）和 `TextField`。

参数沿用 Flutter 的名字；回调接收 Flutter 回调的参数（`onChanged = function(value) ... end`）。Lua 还能使用 `Colors`
（带色阶：`Colors.red.shade100`、`Colors.red[100]`）、`InputDecoration`、`OutlineInputBorder`、`UnderlineInputBorder`、`InputBorder.none` 和
`TextInputType`。

由于 Lua 无法持有 Dart 对象，与 Flutter 有以下不同：

- `TextField` 接收 `text`，即要显示的值：输入框自己维护 controller，只在
  `text` 与当前显示内容不同时才采用它，所以 `onChanged` 加 `text` 就构成一个 Lua 可以清空的受控输入框。
- `Scaffold.appBar` 使用标准工具栏高度。
- 图标是核心的 `Icon` 节点；用 `coreLibrary(icons:)` 注册。

## Teal

`lua/types/flb/ui/material.d.tl` 声明了这个模块，`lua/types/flb/ui/material/prelude.d.tl` 声明它的全局变量：把本包以及
`flutter_lua_bridge_ui` 的 `lua/types` 和 `lua` 加入 `include_dir`，Teal 脚本以
`local ui = require("flb.ui.material.prelude")` 开头。参数名、回调类型和颜色名写错都会成为类型错误。
