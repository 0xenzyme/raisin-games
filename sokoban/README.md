# Raisin Sokoban

终端推箱子。8 关，由易到难。把所有箱子推到目标点上即过关。箱子被推进角落、又不在目标点上时状态行会提示，可以一步一步撤销。

## 文件

| 文件 | 说明 |
| --- | --- |
| `sokoban_core.rsn` | 关卡解析、走动与推动、撤销、卡角检测；纯逻辑 |
| `sokoban.rsn` | 渲染、主循环、按关成绩存档（JSON 文本） |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)，JSON 读写器在 [`../common/jsondoc.rsn`](../common/jsondoc.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test sokoban
$RAISIN build sokoban/sokoban.rsn -o /tmp/sokoban --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/sokoban                 # 从第 1 关开始
scripts/play.sh /tmp/sokoban .sokoban.best    # 第一个参数：每关最少步数的存档文件
```

| 按键 | 作用 |
| --- | --- |
| 方向键或 WASD | 走一步；前方有箱子就推 |
| U | 撤销上一步，推动也一并撤销 |
| R | 重开本关 |
| N / B | 下一关 / 上一关 |
| Q 或 Esc | 退出 |

给存档文件参数时，每关用最少步数通关的成绩写进该文件，下次启动读出来显示在 `best=`。关卡不必按顺序玩，随时可以换关。

文件是 JSON，人能读、能手改：

```json
{"best":[1,4,6,12,15,23,25,25]}
```

`best` 里第 i 个数是第 i 关的最少步数，0 表示还没通关。写回时只动 `best`，文件里别的成员原样保留。不是 JSON 对象的文件（包括早期版本那种每关 8 字节小端 `u64` 的存档）当作没有成绩，从头开始；读进来超过 4 KB 的文件也当作不是自己的。

通关后只响应 N、B、R、Q。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 关卡与测试

内置 8 关，用的是通用记号：`#` 墙、`@` 人、`$` 箱子、`.` 目标、`*` 箱子在目标上、`+` 人在目标上。

每关的最短解来自一个独立的 Python 广度优先求解器，步数/推动数依次是 1/1、4/2、6/2、12/4、15/6、23/7、25/7、25/8。测试用这些解回放每一关，并验证撤销、推动被挡和卡角检测；存档文件的文本也有测试（只写 `best` 数组、保留别的成员、旧的二进制格式读不出来）。

```bash
$RAISIN test sokoban
```

退出码非零即有测试失败。
