# Choosing the Lua source

`flutter_lua_bridge` builds Lua from source with a Dart build hook, for the
target platform, together with the `flb` C shim (`native/flb.h`). Lua 5.3.6,
5.4.9 and 5.5.0 are bundled under `packages/flutter_lua_bridge/third_party/`;
without any setting the hook builds 5.4.

The application selects another source in its workspace root `pubspec.yaml`
(the hook reads these settings from nowhere else):

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      # One of the bundled release lines: 5.3, 5.4 (default) or 5.5.
      lua_version: "5.5"
      # Or a local source tree, relative to the workspace root:
      # lua_source: third_party/lua-5.4
```

- A source tree must contain `src/lua.h` and the Lua library sources. The hook
  checks them against a fixed manifest; the standalone `lua.c` and `luac.c`
  programs are never compiled.
- The hook never downloads: a URL in `lua_source`, or `lua_sha256`, fails
  the build with a pointer to the next section.
- Differences between Lua releases are handled inside `native/flb.c`, so the
  Dart bindings are identical for every release and the hook does not impose
  a version.

## A Lua release that is only an archive

`flutter_lua_bridge_lua_fetch` (in this repository, a dev dependency)
downloads an archive once, verifies its SHA-256 and unpacks it into a local
tree, which `lua_source` then names. The build stays offline, and the
runtime package does not depend on `archive` or `crypto`.

```sh
dart run flutter_lua_bridge_lua_fetch \
  --url https://www.lua.org/ftp/lua-5.4.9.tar.gz \
  --sha256 <64-character digest> \
  --out third_party/lua-5.4.9
```

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      lua_source: third_party/lua-5.4.9
```

Without `--sha256` the command prints the digest to pin next time.

`LuaRuntime.luaVersion` reports the release the application runs on (for
example `504`).
