# 与其他引擎的性能对比

`flutter_lua_bridge` 与 Dart / Flutter 应用能嵌入的其他脚本引擎相比如何。用它判断桥的速度对你的场景是否重要，而不是把它当成选型的唯一依据。

数据来自一个独立的基准测试项目 [`script_engine_benchmarks`](https://github.com/yang-lile/script_engine_benchmarks)：它在每个引擎上运行相同的函数，并在计时前确认各引擎返回相同的结果。桥自身每一项的开销见本仓库的 [`benchmarks/`](https://github.com/yang-lile/flutter_lua_bridge/tree/main/benchmarks)。

## 测试环境

- `flutter_lua_bridge` 0.5.0，Lua 5.4.9，Flutter 3.50.1（Dart 3.14.0）。0.4.1 这个发布版本在两项纯计算的负载上要多花约一倍时间（`fib(25)` 7.0 ms，循环 8.1 ms）：它的中断钩子是一直装着的。
- release 模式（AOT）构建的 Flutter 应用，macOS 27.2，Apple 芯片，测于 2026 年 12 月 15 日夜间至 16 日凌晨。
- 其他引擎都用该 Flutter 版本上能解析到的最新版本；装不上的包不纳入。
- 整套测试跑了十组，每组都在新进程里。一组之内，每个项目预热后运行 1.5 秒（至少 7 次）；下面的每个时间是各组中位数的中位数。每组都等机器空闲才开始，并从不同的引擎起跑。单次运行仍会有波动：[图表报告](https://yang-lile.github.io/script_engine_benchmarks/)画出了每个数字背后样本的分布，并随每次重新测量更新。
- 应用体积是引擎给「用到它的最小 macOS 应用」增加的安装体积，release 构建，同时包含 arm64 和 x86_64 代码。手机应用只带一种架构，大约是一半。

## 结果

越小越好。

| 引擎 | 运行方式 | 启动 | `fib(25)` | 100 万次循环 | 拼接 1 万段字符串 | 排序 1 万个整数 | 哈希表 1 万次读写 | Dart 调脚本 | 脚本调 Dart | 应用体积 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 编译进应用的 Dart | 基线 | | 0.37 ms | 0.62 ms | 0.64 ms | 2.28 ms | 1.41 ms | 15 ns | 1 ns | |
| **[`flutter_lua_bridge`](https://pub.dev/packages/flutter_lua_bridge)** | C 实现的 Lua 5.4，FFI | 32 µs | 2.9 ms | 4.5 ms | 1.57 ms | 2.45 ms | 2.66 ms | 243 ns | 234 ns | +0.80 MB |
| [`jsf`](https://pub.dev/packages/jsf) 1.2.1 | QuickJS，FFI | 412 µs | 4.5 ms | 11.9 ms | 0.79 ms | 3.42 ms | 1.71 ms | 3.1 µs | 2.6 µs | +2.37 MB |
| [`flutter_js`](https://pub.dev/packages/flutter_js) 0.8.7 | JavaScriptCore，FFI | 328 µs | 4.8 ms | 35.3 ms | 1.15 ms | 2.51 ms | 2.86 ms | 1.1 µs | 1.0 µs | +0.29 MB |
| [`fjs`](https://pub.dev/packages/fjs) 3.3.2 | Rust 封装的 QuickJS，FFI | 139 µs | 15.9 ms | 43.8 ms | 2.10 ms | 6.75 ms | 4.56 ms | 4.0 µs | 只有异步方式 | +16.5 MB |
| [`dart_eval`](https://pub.dev/packages/dart_eval) 1.0.2 | Dart 写的字节码虚拟机 | 从源码 8.4 ms，预编译 451 µs | 11.7 ms | 55.4 ms | 3.50 ms | 5.98 ms | 7.36 ms | 524 ns | 759 ns | +19.3 MB |
| [`lua_dardo_plus`](https://pub.dev/packages/lua_dardo_plus) 0.3.1 | Dart 写的 Lua 5.3 虚拟机 | 83 µs | 131 ms | 192 ms | 4.35 ms | 14.1 ms | 6.88 ms | 407 ns | 516 ns | +1.10 MB |
| [`hetu_script`](https://pub.dev/packages/hetu_script) 0.8.0 | Dart 写的字节码虚拟机 | 3.3 ms | 126 ms | 350 ms | 10.9 ms | 12.0 ms | 16.9 ms | 344 ns | 567 ns | +5.26 MB |
| [`js_interpreter`](https://pub.dev/packages/js_interpreter) 0.0.5 | Dart 写的 JavaScript 虚拟机 | 355 µs | 3.77 s | 221 ms | 22.4 ms | 1.84 s | 17.0 ms | 21 µs | 944 ns | +4.43 MB |
| [`d4rt`](https://pub.dev/packages/d4rt) 0.2.6 | Dart 写的语法树解释器 | 136 µs | 4.35 s | 616 ms | 40.8 ms | 42.9 ms | 14.8 ms | 4.9 µs | 1.7 µs | +10.8 MB |

[`flutter_js_runtime`](https://pub.dev/packages/flutter_js_runtime) 1.1.0 的结果与 `flutter_js` 相同，体积增加 0.20 MB。

每个已加载引擎的内存，按命令行程序常驻内存的增量计（近似值；JavaScript 插件未测）：`flutter_lua_bridge` 64 KB，`lua_dardo_plus` 148 KB，`d4rt` 250 KB，`js_interpreter` 887 KB，`dart_eval` 1.1 到 2.1 MB，`hetu_script` 2.2 MB。

## 这些数字说明什么

- **Dart 与脚本之间的调用是桥领先的地方**：任一方向的一次调用约四分之一微秒，是经 FFI 运行的 JavaScript 引擎的 1/4 到 1/16。跨语言调用频繁的代码（界面回调、游戏规则、公式）受益最大。
- **启动是测到的最快的**：创建运行时并加载脚本 32 微秒，所以每个页面或每个任务用一个运行时也负担得起。
- **脚本内部的运算，几个 C 引擎在同一档**。Lua 在递归调用和整数循环上最快，排序持平；QuickJS 拼接字符串只用一半时间，哈希表用时少约三分之一。整数循环也是桥波动最大的一项：单次运行在 3.6 到 6.0 ms 之间，而其他引擎只差百分之几；但最慢的一次仍快于排在其后的引擎。
- **用 Dart 写的引擎在脚本内部的运算上更慢**，从 2 到 12 倍（`dart_eval`）到一千倍以上。它们不需要原生代码，在不能带原生代码的场合这一点很重要。
- **体积**：桥连同 Lua 虚拟机，两种架构合计增加 0.8 MB。只有使用系统自带 JavaScriptCore 的包增加得更少；用 Dart 写的编译器或解释器增加 4 到 19 MB。
- `interrupt()`、`timeLimit` 和 `LuaWorker` 的超时在这些数字里没有开销：桥只在它们触发时才安装钩子（见[运行时 API](runtime-api.md#限制与沙箱)）。

## 这份对比的局限

- 只在一台桌面机器上测。引擎之间的先后顺序在手机上大体成立，绝对时间不成立。请在你要发布的设备上运行基准测试应用。
- JavaScriptCore 只在 macOS 上测过，不要不经测量就把它的数字搬到 iOS。
- 没有测 Windows。在 Windows 上桥仍然靠轮询检查中断，Lua 代码的速度与 0.4.1 相当。
- 这些是微基准：一次调用、一个循环、一张表。主要在等网络或绘制的应用，感觉不到几个较快引擎之间的差别。
- 速度只是标准之一。团队写哪种语言、类型化契约、对非自己编写的脚本的沙箱和限制、给应用增加的体积、商店规则（见[商店合规](store-compliance.md)）同样重要。
