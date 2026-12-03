# flutter_lua_bridge_lua_fetch

下载一个 Lua 源码包，校验其 SHA-256，并解压成本地目录树，供
[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge) 的
`lua_source` 设置使用。

`flutter_lua_bridge` 内置了 Lua 5.3、5.4 和 5.5，也能编译任意本地源码树，但它的构建钩子从不下载。当你想要的 Lua 只有压缩包形式时使用本包：获取一次，把目录树提交或缓存起来，构建就能保持离线且可复现。

> **实验性包。** 用于在开发阶段获取 Lua 发行版的参考实现。它没有发布到
> pub.dev，可能随时变更或移除而不另行通知：请作为 dev dependency 从本仓库依赖它。

```sh
dart run flutter_lua_bridge_lua_fetch \
  --url https://www.lua.org/ftp/lua-5.4.9.tar.gz \
  --sha256 <64-character digest> \
  --out third_party/lua-5.4.9
```

然后在 workspace 根目录的 `pubspec.yaml` 中：

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      lua_source: third_party/lua-5.4.9
```

- 压缩包可以是 zip、tar 或 `.tar.gz`。包含 `src/lua.h` 的最浅一层目录会成为 `--out`。
- 不带 `--sha256` 时，命令会打印所下载内容的摘要，供下次运行时固定。摘要不匹配时直接失败，不会动 `--out`。
- 已存在的 `--out` 只有加 `--force` 才会被替换。
- 符号链接和会跳出输出目录的路径会被拒绝。

`package:flutter_lua_bridge_lua_fetch/flutter_lua_bridge_lua_fetch.dart` 中的
`fetchLuaSource` 能在 Dart 里完成同样的事。
