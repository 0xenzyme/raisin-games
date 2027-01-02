# AGENTS.md

本仓库用 Raisin（`.rsn`）写小游戏，用真实应用压语言，把卡住的问题提到上游。

## 每次开工

1. 读 `docs/PLAN.md`，确认当前阶段和下一款游戏。
2. 读 `docs/ISSUES.md`，对照上游 issue 是否仍阻塞。
3. 同步编译器：`git -C raisin fetch upstream && git -C raisin merge --ff-only upstream/main && git -C raisin push origin main`。完成标准：本地 `raisin`、`origin/main`、`upstream/main` 指向同一提交，或明确记录无法快进的原因。
4. 若上游有新提交：先复查 `docs/ISSUES.md` 里未关闭的 issue 是否已修好；修好的从 workaround 改回正式 API。
5. 做游戏。完成标准：该游戏 README 写清构建/运行/操作；`raisin test` 通过；Linux x86-64 上能跑通主路径。

## 仓库事实

- 游戏源码在各游戏目录；共享约定在 `docs/`。
- `raisin/` 是指向本机编译器 checkout 的软链接，目标是我们的 fork 工作副本。`origin` = `0xenzyme/raisin`，`upstream` = `weiyangzen/raisin`。
- Issue 提到上游 `weiyangzen/raisin`。fork 只用于同步、验证、以及上游未合入前的最小临时补丁。
- 在仓库根目录调用编译器：`raisin test common tetris snake g2048 minesweeper sokoban wordguess sudoku breakout escape gomoku` 跑全部测试，`scripts/linux-smoke.sh` 在 Docker 的 Linux x86-64 容器里跑各游戏的主路径。
- 生成物是 Linux x86-64 ELF。macOS 上 `raisin test` 只跑 RefEval；可玩路径要在 Linux x86-64 上跑，手边没有 Linux 机器时用 `scripts/linux-smoke.sh`；`@test` 的原生部分（RefEval 对原生代码）用 `scripts/linux-native-test.sh`，它把编译器交叉编成 Linux 静态二进制后在容器里跑 `raisin test`。
- 游戏默认用 `--cpu scalar` 构建；用到 `simd::*` 的游戏（打砖块）要 `--cpu avx2`，scalar 目标不接受显式 SIMD 指令。

## 卡住时怎么处理

先做最小复现，再提上游 issue，issue 正文包含复现、源码位置、建议。能绕开的先绕开；绕不开的在 fork 上打最小补丁，并在 `docs/ISSUES.md` 记下补丁与对应 issue。上游合入后回到 `upstream/main`，撤掉临时补丁。

语言坑与当前 workaround 以 `docs/ISSUES.md` 为准。

## 文档入口

- 目标与推进顺序：`docs/PLAN.md`
- 编译器、构建、运行：`docs/SETUP.md`
- 已知语言问题：`docs/ISSUES.md`
