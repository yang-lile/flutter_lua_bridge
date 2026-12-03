# 问题排查

安装、原生构建或生成器失败时该检查什么。目前反馈问题的人还不多，所以这份清单很短：如果你的问题不在其中，请提 issue，附上 `flutter doctor -v` 的输出、目标平台，以及加 `-v` 运行的失败命令。

## `pub add` 装上了 0.1.x，或文档里的 API 不存在

**现象**：`pubspec.yaml` 里写入的是 `flutter_lua_bridge: ^0.1.1`；生成的方法返回 `LuaCallResult<int>`，而文档写的是 `int`；文档里的某个类不存在。

- **Flutter 太旧**。当前的包需要 Flutter 3.47（Dart 3.13）。SDK 较旧时
  pub 不会报错，而是悄悄选用仍兼容它的最新版本。运行 `flutter --version`，然后运行 `flutter upgrade` 和 `flutter pub upgrade --major-versions`。
- **你看的是 `main`**。仓库的 `main` 分支可能描述了尚未发布的改动。请阅读你 `pubspec.lock` 中那个版本在 pub.dev 页面上的 README，或者仓库中
  `<package>/<version>` 标签处的内容。

3.47 之前的 Flutter 版本不再维护，也不做测试，而且这个下限会随时间上调。保持 Flutter 为最新是使用这些包的一部分。

## 原生构建失败

运行时在 Flutter 构建钩子（native assets）里，用自带的 C 源码编译 Lua。钩子使用 Flutter 在该平台本来就需要的 C 工具链，从不下载任何东西。大多数项目无需额外配置；如果构建仍然失败，通常是工具链缺失或不完整。

1. 运行 `flutter doctor -v`，修复它针对你所构建平台报告的问题。
2. 检查该平台的编译器：

   | 目标平台 | 需要 | 常见修复 |
   | --- | --- | --- |
   | iOS、macOS | Xcode 及其命令行工具 | 安装 Xcode，打开一次，运行 `xcode-select --install` |
   | Android | Android NDK | Android Studio → SDK Manager → SDK Tools → NDK；用 `flutter doctor --android-licenses` 接受许可 |
   | Linux | clang 或 gcc | `sudo apt install clang`（或你所用发行版的对应包） |
   | Windows | 带「Desktop development with C++」的 Visual Studio | 在 Visual Studio Installer 中添加该工作负载 |

3. 加 `-v` 重新构建（`flutter build apk -v`、`flutter test -v`）：钩子的输出，连同编译器自身的错误，都在日志里。
4. 如果工具链没问题而错误依旧，可能是钩子的缓存过期了：运行
   `flutter clean`，删除 `.dart_tool/`，然后 `flutter pub get` 并重新构建。

只有在 `hooks: user_defines:` 下加了某项设置时才失败的构建，见[选择 Lua 源码](lua-source.md)：钩子会指出它拒绝的是哪项设置。

## `build_runner` 无法编译构建脚本

**现象**：`'dart compile' does not support build hooks, use 'dart build'
instead.`

当生成器依赖一个带构建钩子的包时，Dart SDK 版本太旧（在 Flutter 3.38 上出现过）。把 Flutter 升级到 3.47 或更高。

## `assets/lua/` 里什么都没有

- `build.yaml` 没有在 `sources` 下列出 `lua/**`，因此 `build_runner` 根本看不到这些文件。`dart run flutter_lua_bridge_codegen:init` 会写出一个可用的 `build.yaml`，并告诉你现有的那个缺了什么。
- `lua/src/` 是空的，或者 Teal 文件有类型错误：这时构建会失败并给出文件、行号和列号，不会写出任何 Lua。

## 应用看不到 Lua 的改动

资源在运行时加载它的时候读取。热重载（hot reload）不会重新读取，热重启（hot restart）会。保持 `dart run build_runner watch` 运行，保存时就会重新编译资源。

## 应用里 `require` 找不到模块

在应用里，`require` 只能找到应用已加载的模块。在需要某个辅助模块的模块之前，先用 `runtime.loadModule('name', source: ...)` 加载它。（`dart run flutter_lua_bridge_codegen:run` 会自行找到 `lua/src`、`lua/types` 和 `lua/test`，所以这个问题只在应用里出现。）

## Web

不支持 Web：Lua 通过 `dart:ffi` 以原生代码运行。支持的平台是 Android、iOS、macOS、Linux 和 Windows。

## 调用在运行时失败

所有失败都是 `LuaBridgeException`；先看它的 `status`。对照表在[快速上手](getting-started.md#日常开发)里。
