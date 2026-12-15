# flutter_lua_bridge_remote

向使用 [`flutter_lua_bridge_ui`](ui.md) 的 Flutter 应用下发 Lua 应用：获取一个由 Lua 模块组成的包，校验、缓存、展示它，出问题时回退到上一个能正常工作的版本。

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

> **实验性包。** 本包作为参考代码，探索通过网络下发 Lua。它没有发布到
> pub.dev，可能随时变更或移除而不另行通知，不建议用于生产环境。向已安装的应用下发代码不保证符合应用商店的规则：请阅读[商店合规](../store-compliance.md)。

## 安装

本包没有发布到 pub.dev。从本仓库依赖它，并以同样方式覆盖它所依赖的本仓库中的其他包：

```yaml
dependencies:
  flutter_lua_bridge_remote:
    git:
      url: https://github.com/yang-lile/flutter_lua_bridge
      path: packages/flutter_lua_bridge_remote
```

## 包

一个包就是一个存放 Lua 模块和 `bundle.json` 的目录：

```json
{
  "name": "shop",
  "version": "1.4.0",
  "entry": "app",
  "modules": {
    "app": {"path": "app.lua", "sha256": "…"},
    "cart": {"path": "cart.lua", "sha256": "…"}
  },
  "requires": {"libraries": ["core", "material"], "api": 1}
}
```

入口模块返回 `App {...}`；其他模块可以用 `require` 加载。用下面的命令生成清单文件：

```sh
dart run flutter_lua_bridge_remote:pack build/shop --name shop --version 1.4.0 --library material
```

然后把该目录作为静态文件提供服务。

## 加载

`LuaBundleLoader.load` 获取 `bundle.json`，下载尚未缓存的模块，逐个校验
SHA-256，并且只在版本完整后才把它提交到
`cacheDirectory/versions/<version>/`。它按顺序采用以下第一个可用的来源：

1. 源当前提供的版本；
2. 缓存中标记为可用的版本，从新到旧；
3. `fallback` 源，通常是应用资源中的一份副本。

以下情况会跳过某个版本：无法下载或校验失败；需要宿主未注册的 widget 库（`requires.libraries`）或更新的包格式（`requires.api`）；或者已被标记为不可用。

`RemoteLuaView` 在全新的 `LuaRuntime` 中运行每个版本，在第一帧之后把它标记为可用，加载或首次渲染失败时标记为不可用，然后展示下一个候选版本。因此一次有问题的发布在每台设备上只会造成一次渲染失败，此后设备停留在上一个可用版本，直到有更新的版本发布。缓存中保留最新的两个可用版本（`keepVersions`）。

## 安全

SHA-256 校验和能发现损坏或不完整的下载，但不能证明包是谁写的：能修改
`bundle.json` 的人同样能修改校验和。请通过 HTTPS 提供包；当脚本必须来自你本人时，在 `verify` 中校验 `bundle.json` 的签名。Lua 代码能使用的标准库取决于创建运行时时的配置。默认运行时有 32 MB 的内存上限，以及每次调用 Lua 半秒的时间上限，因此死循环的脚本会被停下，并当作坏版本处理；你在 `createRuntime` 里自己创建的运行时也应该设置这两项，并且只加载脚本需要的库。
