# flutter_lua_bridge_lua_fetch

Downloads a Lua source archive, verifies its SHA-256 and unpacks it into a
local tree for the `lua_source` setting of
[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge).

`flutter_lua_bridge` bundles Lua 5.3, 5.4 and 5.5 and also compiles any
local source tree, but its build hook never downloads. Use this package
when the Lua you want is only available as an archive: fetch it once,
commit or cache the tree, and builds stay offline and reproducible.

> **Experimental.** A reference for fetching a Lua release at development
> time. It is not on pub.dev and may change or disappear without notice:
> depend on it from this repository, as a dev dependency.

```sh
dart run flutter_lua_bridge_lua_fetch \
  --url https://www.lua.org/ftp/lua-5.4.9.tar.gz \
  --sha256 <64-character digest> \
  --out third_party/lua-5.4.9
```

Then, in the workspace root `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      lua_source: third_party/lua-5.4.9
```

- The archive may be a zip, a tar or a `.tar.gz`. The shallowest directory
  with `src/lua.h` becomes `--out`.
- Without `--sha256` the command prints the digest of what it downloaded,
  to pin in the next run. A mismatch fails without touching `--out`.
- An existing `--out` is replaced only with `--force`.
- Symlinks and paths that leave the output are rejected.

`fetchLuaSource` in `package:flutter_lua_bridge_lua_fetch/flutter_lua_bridge_lua_fetch.dart`
does the same from Dart.
