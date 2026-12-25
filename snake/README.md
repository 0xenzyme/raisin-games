# Raisin Snake

终端贪吃蛇。吃到 `*` 变长，撞墙或撞到自己结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `snake_core.rsn` | 移动、转向、食物、碰撞 |
| `snake.rsn` | 渲染和可玩主循环 |
| `selftest.rsn` | 原生自测，返回码 0 表示通过 |

## 构建

```bash
cd /path/to/raisin-games/raisin
export RAISIN=$PWD/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test /path/to/raisin-games/snake/snake.rsn
$RAISIN build /path/to/raisin-games/snake/snake.rsn -o /tmp/snake --cpu scalar
$RAISIN build /path/to/raisin-games/snake/selftest.rsn -o /tmp/snake_selftest --cpu scalar
```

## 运行

```bash
/path/to/raisin-games/scripts/play.sh /tmp/snake
/path/to/raisin-games/scripts/play.sh /tmp/snake 8     # 更快
```

WASD 或方向键移动，不能直接反向。P 暂停，R 重开，Q 退出。

## 测试

```bash
/tmp/snake_selftest; echo exit=$?    # 期望 0
```
