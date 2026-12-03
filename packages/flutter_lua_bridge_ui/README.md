# flutter_lua_bridge_ui

Build Flutter widget trees from Lua, on
[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge). Lua
scripts read like Flutter code with braces instead of parentheses, and
state is reactive: after an event, only the components that read a changed
value render again in Lua, cross to Dart and rebuild in Flutter.

The package depends on `package:flutter/widgets.dart` only. Material and
Cupertino widgets come from
[`flutter_lua_bridge_ui_material`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_ui_material)
and
[`flutter_lua_bridge_ui_cupertino`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_ui_cupertino),
registered the same way as application widgets, so a core-only app never
pulls them in. To deliver scripts over the network, see
[`flutter_lua_bridge_remote`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_remote).

> **Experimental.** This package explores writing Flutter UI in Lua. It is not on
> pub.dev, may change or disappear without notice, and is not recommended
> for production.

## Install

The package is not on pub.dev. Depend on it from this repository, and
override the packages of the repository it depends on the same way:

```yaml
dependencies:
  flutter_lua_bridge_ui:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_ui
```

## Documentation

[Lua UI](../../docs/experiments/ui.md) in the repository documentation:
usage, writing views, the widget libraries, Teal and performance.
