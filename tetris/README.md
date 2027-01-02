# Raisin Tetris

终端俄罗斯方块。默认可玩：左右移动、旋转、软降、硬降、暂停。也可以跑自动演示。

## 文件

| 文件 | 说明 |
| --- | --- |
| `tetris_core.rsn` | 形状、碰撞、锁定消行 |
| `tetris.rsn` | 渲染、可玩主循环、自动演示 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test tetris/tetris.rsn
$RAISIN build tetris/tetris.rsn -o /tmp/tetris --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/tetris
scripts/play.sh /tmp/tetris 300    # 重力间隔，单位毫秒（默认 400）
/tmp/tetris demo 10 60             # 自动演示：块数、间隔毫秒；有终端时按 q 提前结束
```

| 按键 | 作用 |
| --- | --- |
| A / D 或 ← / → | 左右移动 |
| W 或 ↑ 或 X | 旋转 |
| S 或 ↓ | 软降 |
| 空格 | 硬降 |
| P | 暂停 |
| R | 结束后重开 |
| Q 或 Esc | 退出 |

游戏自己把终端切到 raw 模式，退出时恢复。`scripts/play.sh` 是多出来的一层保险：游戏被 Ctrl-C 或崩溃打断时，由它恢复终端。stdin 不是终端时，可玩模式直接退出并提示。

## 测试

```bash
$RAISIN test tetris/tetris.rsn
```

退出码非零即有测试失败。

块的种类来自 [`../common/rng.rsn`](../common/rng.rsn)（`stdlib::random` 的 PCG64），七种等概率、互不相关，没有 7-bag；演示模式另外用它决定每块的转法、横向落点和每步的移动，生成器种子固定，所以每次演示都一样。
