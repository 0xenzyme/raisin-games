# Raisin Games

用 [Raisin](https://github.com/weiyangzen/raisin)（`.rsn`）写的小游戏合集。目标是用真实游戏压语言，把卡住的问题提到上游。

工作方式见 [docs/PLAN.md](docs/PLAN.md)。编译器与构建见 [docs/SETUP.md](docs/SETUP.md)。

## 游戏列表

| 游戏 | 目录 | 说明 |
| --- | --- | --- |
| Raisin Tetris | [`tetris/`](tetris/) | 可玩的终端俄罗斯方块，也可自动演示 |
| Raisin Snake | [`snake/`](snake/) | 可玩的终端贪吃蛇 |
| Raisin 2048 | [`g2048/`](g2048/) | 可玩的终端 2048 |

可玩模式用 [`scripts/play.sh`](scripts/play.sh) 启动，它会设置终端 raw 模式。

## 仓库

- 游戏：本仓库 [`0xenzyme/raisin-games`](https://github.com/0xenzyme/raisin-games)
- 编译器 fork：[`0xenzyme/raisin`](https://github.com/0xenzyme/raisin)
- 上游语言：[`weiyangzen/raisin`](https://github.com/weiyangzen/raisin)

本地 `raisin/` 是编译器软链接，不入库。
