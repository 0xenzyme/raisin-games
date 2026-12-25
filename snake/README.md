# Raisin Snake

终端贪吃蛇。吃到 `*` 变长，撞墙或撞到自己结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `snake_core.rsn` | 移动、转向、食物、碰撞 |
| `snake.rsn` | 渲染和可玩主循环 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test snake/snake.rsn
$RAISIN build snake/snake.rsn -o /tmp/snake --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/snake
scripts/play.sh /tmp/snake 80    # 每步间隔，单位毫秒（默认 120）
```

WASD 或方向键移动，不能直接反向。P 暂停，R 重开，Q 或 Esc 退出。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 测试

```bash
$RAISIN test snake/snake.rsn
```

退出码非零即有测试失败。
