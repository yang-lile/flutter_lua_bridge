# flutter_lua_bridge

面向 Flutter 的类型化、同步 Dart/Lua 桥接库。用 Dart 描述 API，用 Teal 或 Lua 实现，再通过生成的代码双向调用。Lua 5.3、5.4 和 5.5
随包附带，从源码编译；无需安装任何 Lua 工具链，随应用发布的只有 Lua 本身。

本站描述的是 pub.dev 上的最新版本。[仓库](https://github.com/yang-lile/flutter_lua_bridge/)的 `main` 分支可能比它更新。

> **需要 Flutter 3.47（Dart 3.13）或更高版本，并请保持更新。** 本库在最新的 stable Flutter 上开发；3.47 是测试覆盖的最旧版本，这个下限会不另行通知地上调。低于它时，`flutter pub add` 会悄悄解析到一个旧的
> 0.1.x 版本，本文档并不描述那个版本。实验性包需要最新的 stable Flutter。

## 从哪里开始

- **大多数应用**：[快速上手](getting-started.md)。一步步写出类型化契约；在 Dart 里只需调用四样东西。
- **不用代码生成器运行 Lua**，或契约描述不了的内容：[运行时 API](runtime-api.md)。
- 安装或构建时**出了问题**：[问题排查](troubleshooting.md)。

## 包

**库本身**由三个包组成，发布在 pub.dev 上：

| 包 | 作用 |
| --- | --- |
| [`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge) | 运行时，随应用发布：`LuaRuntime`、`LuaWorker`、编解码器，以及编译 Lua 的构建钩子 |
| [`flutter_lua_bridge_codegen`](https://pub.dev/packages/flutter_lua_bridge_codegen) | 代码生成器，作为 dev 依赖：生成 Dart 客户端和 Teal 声明的 `build_runner` 构建器、Teal 编译器、`init` 和 `run` 命令 |
| [`flutter_lua_bridge_codegen_annotation`](https://pub.dev/packages/flutter_lua_bridge_codegen_annotation) | `@LuaApi`、`@DartApi` 和 `@LuaName`。运行时会重新导出它们，所以应用不必直接依赖这个包 |

1.0.0 之前 API 并不稳定：任何版本都可能改动它，每个包的 changelog
会标明哪些是破坏性变更。

**实验性包**只存在于仓库中。它们不在 pub.dev 上，可能不另行通知地改动或消失，**不建议用于生产环境**。请把它们当作探索和参考代码来看：

| 包 | 探索的方向 |
| --- | --- |
| [`flutter_lua_bridge_ui`](experiments/ui.md) | 用 Lua 写 Flutter UI：`LuaView`、响应式组件、核心组件注册表 |
| [`flutter_lua_bridge_ui_material`](experiments/ui-material.md) | 为它提供 Material 组件和 `Colors` |
| [`flutter_lua_bridge_ui_cupertino`](experiments/ui-cupertino.md) | 为它提供 Cupertino 组件和 `CupertinoColors` |
| [`flutter_lua_bridge_remote`](experiments/remote.md) | 通过网络下发 Lua 的参考实现：经过校验、缓存并可回滚的包，`RemoteLuaView` |
| [`flutter_lua_bridge_lua_fetch`](experiments/lua-fetch.md) | 获取源码的参考实现：下载并校验 Lua 源码包，解压成本地目录供构建钩子使用 |

> **从服务器下发 Lua 属于技术探索。** 无论是
> `flutter_lua_bridge_remote` 还是[运行时加载 Lua](dynamic-lua.md)，都不保证它适合用于生产环境，也不保证使用它的应用符合应用商店的规则。上线前请先阅读[商店合规](store-compliance.md)。

## 平台

| Android | iOS | macOS | Linux | Windows | Web |
| :---: | :---: | :---: | :---: | :---: | :---: |
| ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |

这些是各个包声明支持的平台，也是 pub.dev 上列出的平台。不支持 Web：Lua 通过 `dart:ffi` 以原生代码运行。

**体积。** 运行时会让 release 应用增大约 0.35 MB：arm64 Android APK
增加 353 KB（armeabi-v7a 增加 338 KB，x86_64 增加 328 KB），未签名的
iOS `Runner.app` 增加约 0.4 MB。测量环境为 Flutter 3.50.1 和 Lua 5.4，对比对象是一个空的 `flutter create` 应用和同一个应用再创建一个
`LuaRuntime`。代码生成器和 Teal 不会随应用发布。

## 示例

- [示例应用](https://github.com/yang-lile/flutter_lua_bridge/tree/main/examples/flutter_lua_bridge_example)：一个应用分九章。第 3 章开始使用类型化契约；第 1、2 章直接使用
  `LuaRuntime`；最后一章是一个综合运用全部功能的卡牌对战游戏。
- [基准测试](https://github.com/yang-lile/flutter_lua_bridge/tree/main/benchmarks)：桥接调用和
  Lua 驱动的 UI 的开销，以与基线对比的数字呈现。
- [Lua Studio](https://github.com/yang-lile/lua_studio)，一个独立仓库：用这些包在 Android 手机上编写 Lua 应用、运行它们，并在设备上签名打包成
  APK，类似 AndroLua。
