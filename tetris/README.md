# Raisin Tetris

终端俄罗斯方块。默认可玩：左右移动、旋转、软降、硬降、暂停。也可以跑自动演示。

## 文件

| 文件 | 说明 |
| --- | --- |
| `tetris_core.rsn` | 形状、碰撞、锁定消行、LCG |
| `tetris.rsn` | 渲染、可玩主循环、自动演示 |
| `selftest.rsn` | 原生自测，返回码 0 表示通过 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在编译器 checkout 里执行，游戏路径用绝对路径（`raisin/` 是软链接，相对路径 `../tetris` 会指到编译器目录外面）：

```bash
cd /path/to/raisin-games/raisin
export RAISIN=$PWD/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test /path/to/raisin-games/tetris/tetris.rsn
$RAISIN build /path/to/raisin-games/tetris/tetris.rsn -o /tmp/tetris --cpu scalar
$RAISIN build /path/to/raisin-games/tetris/selftest.rsn -o /tmp/selftest --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
/path/to/raisin-games/scripts/play.sh /tmp/tetris
/path/to/raisin-games/scripts/play.sh /tmp/tetris 30    # 重力间隔，单位百分之一秒
/tmp/tetris demo 10 6                                   # 自动演示，不读键盘
```

| 按键 | 作用 |
| --- | --- |
| A / D 或 ← / → | 左右移动 |
| W 或 ↑ 或 X | 旋转 |
| S 或 ↓ | 软降 |
| 空格 | 硬降 |
| P | 暂停 |
| R | 结束后重开 |
| Q | 退出 |

`scripts/play.sh` 会把终端设成 raw、非阻塞，退出时恢复。直接跑 ELF 时，规范模式会把按键行缓冲，游戏会停在第一次读键盘。

## 测试

```bash
# Linux x86-64
/tmp/selftest; echo exit=$?    # 期望 0
```
