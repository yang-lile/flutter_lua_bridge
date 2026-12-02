## 0.1.0

- First release: `fetchLuaSource` and the `flutter_lua_bridge_lua_fetch`
  command download a Lua source archive (zip, tar or tar.gz), verify its
  SHA-256 and unpack it into a local tree for the `lua_source` setting of
  `flutter_lua_bridge`. The build hook of `flutter_lua_bridge` no longer
  downloads archives itself.
