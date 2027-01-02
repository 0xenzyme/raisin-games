# Raisin Escape

文字密室逃脱。你醒在守塔人的小屋里，前门锁着，人不见了；在五个房间里找东西、开东西、读东西，29 步走出大门。每一次交互都是按名字找东西：`take brass key`、`pry crate with crowbar`、`go to the kitchen`、`dial 1871`。

这是仓库里第一款用 `stdlib::hashmap` 的游戏。屋里 21 件东西、18 个动词、6 个方向加 5 个房间，每一样都有好几个名字（71 个物品名、59 个动词条、24 个地名），开局时各建一张 `HashMap64`：名字的 FNV-1a 哈希 → 表项下标。同一串字可以指两样东西（`key` 既是黄铜钥匙也是铁钥匙，`door` 既是前门也是后门），同哈希的表项用 `next` 链起来，找到后再逐字核对。

## 文件

| 文件 | 说明 |
| --- | --- |
| `escape_core.rsn` | 三张名字表和它们的建造、解析器（切词、最长匹配、介词、消歧）、房间与物品规则、谜题链、29 步的通关路线；纯逻辑，strict 模式（`raisin check`：194 处内存访问，169 处静态证明） |
| `escape.rsn` | 房间和物品的文字、每条回复的句子、行输入、`demo`/`solve`/玩的三种主循环；`@verify(checked)`。屏幕是一块文本缓冲区，`render` 把一条回复写进去，主循环再写出来，测试读的就是这块缓冲区 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test escape
$RAISIN build escape/escape.rsn -o /tmp/escape --cpu scalar
```

生成 Linux x86-64 ELF。Apple Silicon 上要跑可玩路径，用 `scripts/linux-smoke.sh` 在 Docker 的 x86-64 容器里跑。

## 运行

```bash
scripts/play.sh /tmp/escape            # 玩
scripts/play.sh /tmp/escape demo       # 自己玩：把通关路线一行一行打出来，走出门后退出
/tmp/escape solve                      # 不要终端：跑一遍通关路线，打印步数，正常退出码 0
```

`solve` 不碰终端、没有随机，同一条命令永远给出同一行：

```
escape solve: escaped in 29 moves
```

路线走不通时打印 `escape solve: FAILED at line k`，退出码 1。`scripts/linux-smoke.sh` 用它做 Linux x86-64 上的主路径检查。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，`demo` 和可玩模式直接退出（码 2）并提示。

## 操作

一行一条命令，大小写随意，`the`、`a`、`an` 忽略。Backspace 删一个字符，Enter 提交，Esc 退出。

| 命令 | 作用 |
| --- | --- |
| `look` / `look at 床` / `x bed` | 看房间，或看一件东西 |
| `take candle` / `get` / `pick up` / `grab` | 拿起身边的可拿之物 |
| `drop` | 放下 |
| `open cupboard` / `close` | 开关。锁着的要说 `unlock desk with brass key`，钉死的要 `pry crate with crowbar`（或 `pry crate`，手里有撬棍就行） |
| `light candle` | 点可燃之物，手里要有火柴 |
| `move painting` / `push` / `pull` | 挪开能挪的东西 |
| `read letter` | 读字 |
| `use 撬棍 on 木箱` | 通用形式：工具用在东西上 |
| `north` / `n` / `go north` / `go to kitchen` / `go up` | 走。六个方向，或房间的名字 |
| `dial 1871` / `enter 1871` | 拨保险柜的四位数 |
| `inventory` / `i` | 手里有什么 |
| `hint` | 按进度给提示，从 cellar 太黑到走出门，共 8 条 |
| `restart` / `again` | 重开 |
| `help` / `quit` | 帮助，退出 |

名字的歧义会问：`Which do you mean, a brass key or an iron key?`，这时多给一个词。看不见的东西等于不存在：`take crowbar` 在没看过床之前是 `You see no crowbar here.`。地窖没光时什么也看不见、什么也做不了，除了走和数手里的东西。

## 谜题链

```
hall ─north─ kitchen ─down─ cellar        bedroom（楼上）
 │               │                         │
 │               └ cupboard → candle       └ examine bed → crowbar
 └ east ─ study                              wardrobe：钥匙孔灌了铅，故意的
           │
           ├ shelf → logbook：First lit in 1871
           ├ desk（黄铜钥匙）→ letter：密码是灯第一次亮的年份
           └ move painting → safe（1871）→ iron key → 前门
```

厨柜里有蜡烛，桌上有火柴；点了蜡烛才能下地窖；地窖的木箱钉死，要楼上的撬棍；撬开是黄铜钥匙，开书房的桌子；信和航海日志合起来给出保险柜的密码；柜里的铁钥匙开前门。`progress` 按物品位置和状态算出 0 到 7 的进度，提示跟着它走。

## 名字表与解析器

- **建表**：`build_names` 把 `"owner:alias;"` 的字符串逐条切开，`hash_text`（FNV-1a）算哈希，`hm_insert(map, hash, index)`；同哈希的旧表项挂到新表项的 `next` 上，所以表是一个 `HashMap64` 加四条平行的 `u64` 切片（`start`、`len`、`owner`、`next`）。strict 模式下 `Names` 结构体的四条长度关系写进每条用它的函数的 `requires`，因为结构体一旦经过 `inout` 或者从函数返回，字段长度的事实就没了。
- **找名字**：`find_entry` 用哈希找到链头，沿 `next` 走，`entry_text_eq` 逐字核对。
- **解析**：`split_words` 切词，`resolve` 从每个词位起试 1 到 3 个词的名字（`iron key`、`match box`、`log book`），取最长；第一个词查动词表，单独的方向词当 `go`，`enter` 后面不是数字时也当 `go`；`with`/`on`/`to`/`using` 把句子分成东西和工具。`find_entry` 返回的是“当前房间里可见的东西”，隐藏的和别屋的找不到；一个名字在视野里对上两样就报歧义。
- **数字**：`dial`/`enter`/`type`/`turn`/`set` 后面的词用 `str::str_parse_u64` 解析，等于 `CODE` 就开柜。

strict 模式下的几处写法（都记在 [ISSUES.md](../docs/ISSUES.md)）：

- `go_dir`、`go_phrase` 带 `requires(g.room < ROOMS) ensures(g.room < ROOMS)`：过了 `inout` 调用之后，关于 `g` 只剩下被调方 `ensures` 写出来的事实。
- 名字表由 `make_table` 从 arena 里建出来，带 `ensures(result.start.len >= cap)` 等四条，调用方据此满足 `find_entry` 的 `requires`。
- 屏幕那边的帮手 `play_cmd` 把核心对表的要求全写成 `requires`，一个函数里调用二十多次，每个调用点都证得出（#46、#52 在 v1.0.1 修了）。

## 测试

```bash
$RAISIN test escape
```

退出码非零即有测试失败。核心的测试检查：三张表建起来后 `len` 是 68、59、24（不同哈希的个数），`key` 的链上有两把钥匙；切词和拼回；`the cottage` 一条龙：门锁着、别处走不通、不认识的词、歧义、黑、点灯、撬、开桌、读信、拨号、两把钥匙都在视野时 `take key` 要问，走出门后什么都不再发生，重开后 29 步通关。屏幕的测试检查：三张文字表和核心的数目对得上、没有多余的 `|`；`Hall`、`You see: ...`、`Ways out: ...`；每类回复的句子，包括句首大写（`The candle catches and burns.`）、不带冠词的 `You see no steel safe here.`、带引号的 `You see no 'sword' here.`；通关路线的每一步落在屏幕上，最后一行是 `You escaped in 29 moves.`；数字写入和缓冲区末尾的截断。
