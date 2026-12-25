# Raisin 2048

终端 2048。相同数字滑到一起合并，棋盘无法再移动时结束。

## 文件

| 文件 | 说明 |
| --- | --- |
| `g2048_core.rsn` | 滑动合并、落子、胜负 |
| `g2048.rsn` | 渲染和可玩主循环 |
| `selftest.rsn` | 原生自测，返回码 0 表示通过 |

## 构建

```bash
cd /path/to/raisin-games/raisin
export RAISIN=$PWD/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test /path/to/raisin-games/g2048/g2048.rsn
$RAISIN build /path/to/raisin-games/g2048/g2048.rsn -o /tmp/g2048 --cpu scalar
$RAISIN build /path/to/raisin-games/g2048/selftest.rsn -o /tmp/g2048_selftest --cpu scalar
```

## 运行

```bash
/path/to/raisin-games/scripts/play.sh /tmp/g2048
```

WASD 或方向键滑动。R 重开，Q 退出。合成 2048 后可以继续玩。

## 测试

```bash
/tmp/g2048_selftest; echo exit=$?    # 期望 0
```
