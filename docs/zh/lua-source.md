# 选择 Lua 源码

`flutter_lua_bridge` 用 Dart 构建钩子针对目标平台从源码构建 Lua，同时编译 `flb` C 适配层（`native/flb.h`）。Lua 5.3.6、5.4.9 和 5.5.0
随包放在 `packages/flutter_lua_bridge/third_party/` 下；不做任何设置时，钩子构建 5.4。

应用在其 workspace 根目录的 `pubspec.yaml` 中选择其他源码（钩子只从这里读取这些设置）：

```yaml
hooks:
  user_defines:
    flutter_lua_bridge:
      # One of the bundled release lines: 5.3, 5.4 (default) or 5.5.
      lua_version: "5.5"
      # Or a local source tree, relative to the workspace root:
      # lua_source: third_party/lua-5.4
```

- 源码目录必须包含 `src/lua.h` 和 Lua 库的源文件。钩子会对照一份固定清单检查它们；独立程序 `lua.c` 和 `luac.c` 永远不会被编译。
- 钩子从不下载：在 `lua_source` 里写 URL，或设置 `lua_sha256`，都会让构建失败，并提示你去看下一节。
- 不同 Lua 版本之间的差异都在 `native/flb.c` 内部处理，因此 Dart 绑定对每个版本都完全相同，钩子也不强制某个版本。

## 只有源码包的 Lua 版本

`flutter_lua_bridge_lua_fetch`（在本仓库中，作为 dev 依赖）只下载一次源码包，校验其 SHA-256，并解压成本地目录，再由 `lua_source` 指向它。构建过程保持离线，运行时包也不依赖 `archive` 或 `crypto`。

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

不带 `--sha256` 时，命令会打印出摘要，供下次固定使用。

`LuaRuntime.luaVersion` 返回应用实际运行的 Lua 版本（例如 `504`）。
