# flutter_lua_bridge_ui_cupertino

为 [`flutter_lua_bridge_ui`](ui.md) 提供 Cupertino 组件：一个面向 `package:cupertino_ui` 的 widget 注册表，以及 `flb.ui.cupertino` Lua
模块。它不依赖 Material。

```dart
LuaView(runtime: lua, source: luaSource, libraries: [cupertinoLibrary()])
```

```lua
return App {
  store = { wifi = true, mode = "day" },
  view = function(store)
    return CupertinoPageScaffold {
      navigationBar = CupertinoNavigationBar { middle = Text { "Settings" } },
      child = CupertinoListSection.insetGrouped { children = {
        CupertinoListTile {
          title = Text { "Wi-Fi" },
          trailing = CupertinoSwitch {
            value = store.wifi,
            onChanged = function(value) store.wifi = value end,
          },
        },
        CupertinoSegmentedControl {
          groupValue = store.mode,
          children = {
            { value = "day", child = Text { "Day" } },
            { value = "night", child = Text { "Night" } },
          },
          onValueChanged = function(value) store.mode = value end,
        },
      } },
    }
  end,
}
```

> **实验性包。** 本包探索用 Lua 编写 Flutter UI。它没有发布到 pub.dev，可能随时变更或移除而不另行通知，不建议用于生产环境。

## 安装

本包没有发布到 pub.dev。从本仓库依赖它，并以同样方式覆盖它所依赖的本仓库中的其他包：

```yaml
dependencies:
  flutter_lua_bridge_ui_cupertino:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui_cupertino
```

## 组件

`CupertinoActivityIndicator`、`CupertinoButton`（以及 `.filled`）、`CupertinoListSection`（以及 `.insetGrouped`）、`CupertinoListTile`、`CupertinoNavigationBar`、`CupertinoPageScaffold`、`CupertinoSegmentedControl`、`CupertinoSlider`、`CupertinoSwitch` 和
`CupertinoTextField`，参数沿用 Flutter 的名字。Lua 还能使用
`CupertinoColors`。

由于 Lua 的特性，与 Flutter 有以下不同：

- `CupertinoSegmentedControl.children` 是由 `{ value = ..., child = ... }`
  组成的列表：Lua 表没有顺序。
- `CupertinoColors` 存的是每个动态颜色的浅色变体。
- `CupertinoTextField` 接收 `text`，与 `flutter_lua_bridge_ui_material` 中的
  `TextField` 一样。

## Teal

`lua/types/flb/ui/cupertino.d.tl` 和 `lua/types/flb/ui/cupertino/prelude.d.tl`
分别声明这个模块和它的全局变量；Teal 脚本以
`local ui = require("flb.ui.cupertino.prelude")` 开头。
