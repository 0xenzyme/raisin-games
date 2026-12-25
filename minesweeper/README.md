# Raisin Minesweeper

终端扫雷。第一次点击保证不踩雷；数字周围插满旗后，在它上面再按一次会翻开其余邻格。踩雷或翻遍所有安全格时结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `mines_core.rsn` | 布雷、漫延展开、双键展开、插旗、胜负；纯逻辑 |
| `minesweeper.rsn` | 渲染、主循环、计时、最佳纪录 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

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

给第四个参数时，最快的获胜用时（毫秒）写进该文件，下次启动读出来显示在 `best=`。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 测试

```bash
$RAISIN test minesweeper/minesweeper.rsn
```

退出码非零即有测试失败。随机数生成器和布雷布局的测试期望值是独立算出来的参考结果。
