# flutter_lua_bridge_lua_fetch

Downloads a Lua source archive, verifies its SHA-256 and unpacks it into a
local tree for the `lua_source` setting of
[`flutter_lua_bridge`](../flutter_lua_bridge).

`flutter_lua_bridge` bundles Lua 5.3, 5.4 and 5.5 and also compiles any
local source tree, but its build hook never downloads. Use this package
when the Lua you want is only available as an archive: fetch it once,
commit or cache the tree, and builds stay offline and reproducible.

> **Experimental.** A reference for fetching a Lua release at development
> time. It is not on pub.dev and may change or disappear without notice:
> depend on it from this repository, as a dev dependency.

## Documentation

[Lua source archives](../../docs/experiments/lua-fetch.md) in the repository documentation:
the command, its options and the archive formats.
