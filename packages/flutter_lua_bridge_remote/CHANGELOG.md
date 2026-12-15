## 0.1.3

- Requires `flutter_lua_bridge` 0.5.0.
- The default runtime of `RemoteLuaView` has a time limit of half a second
  per call into Lua, next to its memory limit: a delivered script that
  loops is stopped, marked bad, and the view falls back to the last good
  version.

## 0.1.2

- Documentation only. The README is short and links to the package's page
  in `docs/experiments/`, part of the documentation site.

## 0.1.1

- Requires `flutter_lua_bridge` 0.4.0.
- The README says that the package is an experiment: not on pub.dev, not
  recommended for production.

## 0.1.0

- First release: `bundle.json` manifests, `LuaBundleLoader` (SHA-256
  checks, versioned cache, fallback to the last good version and a built-in
  bundle), HTTP, asset, directory and memory sources, `RemoteLuaView` and
  the `pack` command.
