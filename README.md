# Raisin Games

用 [Raisin](https://github.com/weiyangzen/raisin)（`.rsn`）写的小游戏合集。目标是用真实游戏压语言，把卡住的问题提到上游。

工作方式见 [docs/PLAN.md](docs/PLAN.md)。编译器与构建见 [docs/SETUP.md](docs/SETUP.md)。

## 游戏列表

| 游戏 | 目录 | 说明 |
| --- | --- | --- |
| Raisin Tetris | [`tetris/`](tetris/) | 可玩的终端俄罗斯方块，也可自动演示 |
| Raisin Snake | [`snake/`](snake/) | 可玩的终端贪吃蛇 |
| Raisin 2048 | [`g2048/`](g2048/) | 可玩的终端 2048 |
| Raisin Minesweeper | [`minesweeper/`](minesweeper/) | 可玩的终端扫雷，可记录最佳用时 |
| Raisin Sokoban | [`sokoban/`](sokoban/) | 可玩的终端推箱子，8 关，可撤销，可记录每关最少步数 |
| Raisin Word Guess | [`wordguess/`](wordguess/) | 可玩的终端猜单词（Wordle 式），可用自己的词表 |
| Raisin Sudoku | [`sudoku/`](sudoku/) | 可玩的终端数独，4×4、9×9、16×16，三档难度，每题唯一解 |
| Raisin Breakout | [`breakout/`](breakout/) | 可玩的终端打砖块，三关；浮点物理，砖块碰撞和火花用 SIMD，需要 AVX2 |

游戏自己会把终端切到 raw 模式；用 [`scripts/play.sh`](scripts/play.sh) 启动，游戏被打断时它会恢复终端。

## 仓库

- 游戏：本仓库 [`0xenzyme/raisin-games`](https://github.com/0xenzyme/raisin-games)
- 编译器 fork：[`0xenzyme/raisin`](https://github.com/0xenzyme/raisin)
- 上游语言：[`weiyangzen/raisin`](https://github.com/weiyangzen/raisin)

本地 `raisin/` 是编译器软链接，不入库。
