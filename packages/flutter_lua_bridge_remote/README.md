# flutter_lua_bridge_remote

Deliver Lua apps to a Flutter app that uses
[`flutter_lua_bridge_ui`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/packages/flutter_lua_bridge_ui):
fetch a bundle of Lua modules, verify it, cache it, show it, and fall back
to the last version that worked.

```dart
RemoteLuaView(
  loader: LuaBundleLoader(
    source: HttpBundleSource(Uri.parse('https://example.com/lua/shop/')),
    cacheDirectory: Directory('${support.path}/lua/shop'), // one per bundle
    fallback: AssetBundleSource('assets/lua/shop/'),       // built-in copy
  ),
  libraries: [coreLibrary(icons: icons), materialLibrary()],
  loading: (context) => const Center(child: CircularProgressIndicator()),
  fallback: (context, error) => const Text('Unavailable'),
)
```

> **Experimental.** This package explores delivering Lua over the network, as
> reference code. It is not on
> pub.dev, may change or disappear without notice, and is not recommended
> for production. Delivering code to an installed app is not
> guaranteed to comply with the rules of an app store: read
> [Store compliance](https://github.com/yang-lile/flutter_lua_bridge/blob/main/docs/store-compliance.md).

## Install

The package is not on pub.dev. Depend on it from this repository, and
override the packages of the repository it depends on the same way:

```yaml
dependencies:
  flutter_lua_bridge_remote:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_remote
```

## Documentation

[Remote bundles](../../docs/experiments/remote.md) in the repository documentation:
bundles, loading, fallbacks and security.
