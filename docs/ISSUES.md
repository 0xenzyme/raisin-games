# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

目前没有。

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
- 方向键是 `ESC [ X` 三个字节，`read_key` 在只读到 ESC 时会再等一小会儿，避免把方向键误判成退出。

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
