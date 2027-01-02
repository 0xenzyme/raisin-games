# Raisin Minesweeper

终端扫雷。第一次点击保证不踩雷；数字周围插满旗后，在它上面再按一次会翻开其余邻格。踩雷或翻遍所有安全格时结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `mines_core.rsn` | 布雷、漫延展开、双键展开、插旗、胜负；纯逻辑 |
| `minesweeper.rsn` | 渲染、主循环、计时、按棋盘配置的最佳纪录（JSON 文件） |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)，JSON 读写器在 [`../common/jsondoc.rsn`](../common/jsondoc.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test minesweeper/minesweeper.rsn
$RAISIN build minesweeper/minesweeper.rsn -o /tmp/minesweeper --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/minesweeper                 # 16x12，雷数是格数的五分之一
scripts/play.sh /tmp/minesweeper 30 16 99        # 列、行、雷数
scripts/play.sh /tmp/minesweeper 9 9 10 .minesweeper.best   # 第四个参数：最佳用时存档文件
```

| 按键 | 作用 |
| --- | --- |
| 方向键或 WASD | 移动光标 |
| 空格或回车 | 翻开。在已翻开的数字上按时，如果周围旗数等于数字，就翻开其余邻格 |
| F | 插旗或取消 |
| R | 重开 |
| Q 或 Esc | 退出 |

给第四个参数时，最快的获胜用时（毫秒）写进该文件，下次启动读出来显示在 `best=`。文件是 JSON，每种棋盘配置（列数、行数、雷数）各记一个，互不干扰：

```json
{"best":{"16x12/20":12345,"4x4/7":456}}
```

键是 `列x行/雷`。写回时只动当前棋盘的那一项，别的棋盘和文件里别的成员原样保留。不是 JSON 对象的文件（包括早期版本那种只写一个毫秒数的文件）当作没有纪录；读进来超过 8 KB 的文件也当作不是自己的。

雷在第一次点击之后才布：点击处 3x3 之外的候选格写进一个数组，用 `stdlib::random::shuffle_u64` 洗一遍，前「雷数」个就是雷，所以每一组雷的概率相同，第一下永远不是雷。生成器是 [`../common/rng.rsn`](../common/rng.rsn) 的 PCG64，种子取自 `os::getrandom`。最大的盘面 40x30 要约 75 KB 的数组，arena 开了 128 KB（`ARENA_BYTES`，预算写在旁边）；不够时进程以 Illegal instruction 结束，没有任何提示。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 测试

```bash
$RAISIN test minesweeper/minesweeper.rsn
```

退出码非零即有测试失败。布雷布局的期望值是用独立写的 PCG64 按 O'Neill 的规范算出来的参考结果；另有固定种子的 2100 次布雷，验证点击处周围九格从不有雷、每格被布雷的次数都在均值附近、每次恰好五颗。
