# flutter_lua_bridge_ui_cupertino

Cupertino widgets for
[`flutter_lua_bridge_ui`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_ui):
a widget registry for `package:cupertino_ui` and the `flb.ui.cupertino` Lua
module. It does not depend on Material.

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

> **Experimental.** This package explores writing Flutter UI in Lua. It is not on
> pub.dev, may change or disappear without notice, and is not recommended
> for production.

## Install

The package is not on pub.dev. Depend on it from this repository, and
override the packages of the repository it depends on the same way:

```yaml
dependencies:
  flutter_lua_bridge_ui_cupertino:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui_cupertino
```

## Documentation

[Cupertino widgets](../../docs/experiments/ui-cupertino.md) in the repository documentation:
the widget list and its Teal declarations.
