# Raisin 2048

终端 2048。相同数字滑到一起合并，棋盘无法再移动时结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `g2048_core.rsn` | 滑动合并、落子、胜负 |
| `g2048.rsn` | 渲染和可玩主循环 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test g2048/g2048.rsn
$RAISIN build g2048/g2048.rsn -o /tmp/g2048 --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/g2048
```

WASD 或方向键滑动。R 重开，Q 或 Esc 退出。合成 2048 后可以继续玩。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 测试

```bash
$RAISIN test g2048/g2048.rsn
```

退出码非零即有测试失败。
