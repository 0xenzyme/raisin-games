# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

| Issue | 现象 | 游戏侧现状 |
| --- | --- | --- |
| [#1](https://github.com/weiyangzen/raisin/issues/1) | `os::*` 没有单调时钟、超时读 stdin、termios/ioctl | 用 `/proc/uptime` 计时；键盘走 `scripts/play.sh` 设置的 `stty -icanon min 0 time 0`，再用 `os::read_file("/dev/tty")`。`read_file` 在 read 返回 0 时结束，所以这样可以非阻塞取键。规范模式下这次读取会一直等到回车 |
| [#2](https://github.com/weiyangzen/raisin/issues/2) | `inout` 标量参数不写回，也不报错 | 游标用返回值传递 |
| [#3](https://github.com/weiyangzen/raisin/issues/3) | `raisin test` 不把 `@test fn -> u64` 的非零返回当成失败 | 自测同时提供返回码为 0 的 native `selftest`；不要只信 `raisin test` 的退出码 |
| [#4](https://github.com/weiyangzen/raisin/issues/4) | 跨模块同名 `const` 报 `E_DUP_CONST` | 不同模块的常量用不同名字 |
| [#5](https://github.com/weiyangzen/raisin/issues/5) | `stdlib::` 依赖 CWD / 入口文件向上查找 `stdlib/` | 在本仓库的 `raisin/` 目录下调用编译器 |

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
