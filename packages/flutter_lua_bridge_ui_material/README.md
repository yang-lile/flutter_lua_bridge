# flutter_lua_bridge_ui_material

Material widgets for
[`flutter_lua_bridge_ui`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_ui):
a widget registry for `package:material_ui` and the `flb.ui.material` Lua
module, so Lua scripts write Material screens the way Flutter does.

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

> **Experimental.** This package explores writing Flutter UI in Lua. It is not on
> pub.dev, may change or disappear without notice, and is not recommended
> for production.

## Install

The package is not on pub.dev. Depend on it from this repository, and
override the packages of the repository it depends on the same way:

```yaml
dependencies:
  flutter_lua_bridge_ui_material:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui_material
```

## Documentation

[Material widgets](../../docs/experiments/ui-material.md) in the repository documentation:
the widget list and its Teal declarations.
