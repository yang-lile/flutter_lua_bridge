# 项目架构

仓库使用 Dart workspace 管理八个包：运行时、注解和生成器三个桥接包，
`flutter_lua_bridge_ui`、`flutter_lua_bridge_ui_material`、
`flutter_lua_bridge_ui_cupertino`、`flutter_lua_bridge_remote` 四个从 Lua 构建
widget 的包，以及把 Lua 源码压缩包下载成本地源码树的命令行工具
`flutter_lua_bridge_lua_fetch`（构建钩子本身不联网）。应用在运行期只依赖运行时（用 Lua 写界面时再加 UI 包）；注解由运行时
再导出；生成器和 `build_runner` 是开发期依赖。运行时不依赖生成器，生成器依赖
运行时（用它来运行 Teal 编译器）。UI 包的分层规则见 [`AGENTS.md`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/AGENTS.md)。

```mermaid
flowchart LR
  Contract["lib/bridge/*.dart<br/>手写契约"] --> Builders["flutter_lua_bridge_codegen<br/>build_runner"]
  Builders --> Dart["lib/bridge/*.g.dart"]
  Builders --> Types["lua/types/*_bridge.d.tl"]
  Logic["lua/src/*.tl / *.lua<br/>业务逻辑"] --> Teal["内置 tl.lua"]
  Types --> Teal
  Teal --> Lua["assets/lua/*.lua"]
  Dart --> Runtime["flutter_lua_bridge"]
  Lua --> Runtime
  Runtime --> Native["Lua 5.3 / 5.4 / 5.5 native asset"]
```

`flutter_lua_bridge_codegen_annotation` 只包含 `@LuaApi`、`@DartApi`、
`@LuaName`。`flutter_lua_bridge_codegen` 提供三个
Builder：生成 Dart part、生成 Teal 声明、把 Teal 编译成 Lua。
`flutter_lua_bridge` 负责 `LuaRuntime`、值编解码和 Native Assets。

## 目录约定

```text
examples/flutter_lua_bridge_example/
├── build.yaml                   # 把 lua/** 加入构建输入
├── tlconfig.lua                 # 编辑器和 Lua 单测运行器使用；构建不读
├── lib/bridge/
│   ├── battle.dart              # 手写契约
│   └── battle.g.dart            # 生成：客户端、注册函数、编解码
├── lua/
│   ├── src/cards.tl             # 手写 Teal / Lua
│   ├── test/*_test.tl           # 手写：脱离 App 运行的 Lua 侧入口
│   └── types/battle_bridge.d.tl # 生成：Teal 声明
└── assets/lua/cards.lua         # 生成：编译产物，作为 Flutter asset
```

`dart run build_runner build` 一条命令完成全部生成。运行时只接收编译后的 Lua
文本；Teal 和生成器都属于开发期工具链，不需要 LuaRocks、Cyan 或系统 Lua。
`dart run flutter_lua_bridge_codegen:run` 不启动 App，直接在 `LuaRuntime` 上
运行 `lua/test` 里的入口，用来单独测试 Lua 侧。

设计细节见 [`codegen-design.md`](codegen-design.md)。

检查与发布流程见 [`development.md`](development.md)，维护规则见
[`AGENTS.md`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/AGENTS.md)。
