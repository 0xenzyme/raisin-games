# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

| Issue | 现象 | 游戏侧现状 |
| --- | --- | --- |
| [#10](https://github.com/weiyangzen/raisin/issues/10) | 没有 `main` 时 `raisin build` 和 `raisin check` 仍然成功，生成的 ELF 会调用排在最前的函数 | 只有 `@test` 的模块不要拿去 build；可玩主路径靠 `scripts/linux-smoke.sh` 核对产物 |
| [#11](https://github.com/weiyangzen/raisin/issues/11) | `requires(...)` 里的常量表达式（`COLS * ROWS`、`2u64 * CELLS`）被证明器静默忽略，写成单个常量名或字面量才生效 | core 模块用 `@verify(checked)`；要写 `requires` 时先把表达式定义成一个 `const` |
| [#12](https://github.com/weiyangzen/raisin/issues/12) | `strict` 模式证不了运行时宽度的二维下标 `t[y * cols + x]` | 棋盘类代码用 `@verify(checked)` |
| [#13](https://github.com/weiyangzen/raisin/issues/13) | `--cache-dir` 的缓存 key 不含编译器版本，升级编译器后会返回旧编译器的产物 | 不使用 `--cache-dir` |
| [#14](https://github.com/weiyangzen/raisin/issues/14) | `&&`、`||` 不短路，`i < n && a[i] == x` 右边的读取照样执行，越界即 trap | 守卫用嵌套 `if`，不把切片读取放在 `&&`、`||` 右侧 |
| [#15](https://github.com/weiyangzen/raisin/issues/15) | `raisin test` 不说测试为什么 trap，编译错误只打印 Debug 结构 | 测试 trap 时用 `raisin run <file> --ref` 跑同样的调用拿原因 |
| [#16](https://github.com/weiyangzen/raisin/issues/16) | `ensures(...)` 调用方用不上；返回常量时自己也证不过 | 需要的事实（如 `RingBuf::new` 的 `cap > 0`）在调用处用显式检查重述 |

## 已解决

我们提的 #1–#5 都在上游 v0.4（`b62b68f`）解决，2026-12-25 复查实测后，游戏已改回正式 API：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#1](https://github.com/weiyangzen/raisin/issues/1) | `os::*` 没有单调时钟、超时读 stdin、termios/ioctl | [`common/term.rsn`](../common/term.rsn)：`os::monotonic_ms()` 计时，`os::stdin_read_timeout()` 阻塞等键，`os::stdin_raw()` 切 raw 模式，`os::getrandom()` 取种子 |
| [#2](https://github.com/weiyangzen/raisin/issues/2) | `inout` 标量参数不写回，也不报错 | 渲染游标用 `pos: inout u64` |
| [#3](https://github.com/weiyangzen/raisin/issues/3) | `raisin test` 不把 `@test fn -> u64` 的非零返回当成失败 | 只看 `raisin test` 的退出码；为此复制的 `selftest.rsn` 已删除 |
| [#4](https://github.com/weiyangzen/raisin/issues/4) | 跨模块同名 `const` 报 `E_DUP_CONST` | 常量按模块隔离，不需要再回避同名 |
| [#5](https://github.com/weiyangzen/raisin/issues/5) | `stdlib::` 依赖 CWD / 入口文件向上查找 `stdlib/` | 在任意目录调用编译器；要指定时用 `--stdlib` 或 `RAISIN_STDLIB` |

## 用这些 API 时注意

- `os::stdin_raw` 只关了 ICANON 和 ECHO，ISIG 还开着。Ctrl-C 杀掉游戏后终端仍是 raw，所以 `scripts/play.sh` 保留恢复终端的 trap。
- stdin 不是终端时 `os::stdin_raw(true)` 返回 `-25`（ENOTTY）。游戏要检查返回值并退出；否则 `os::stdin_read_timeout` 会立即返回 0，主循环空转。
- 方向键是 `ESC [ X` 三个字节。`read_key` 每次只取一个字节，在只读到 ESC 时会再等一小会儿：连发的按键逐个解码，单独的 ESC 才是退出。
- 函数返回的 `Slice<u8>` 和 `inout` 切片一起传参前要 `disjoint_check(a, b);`，直接写字面量则不用。

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
