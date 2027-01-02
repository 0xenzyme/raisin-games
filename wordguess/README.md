# Raisin Word Guess

终端猜单词（Wordle 式）。6 次机会猜一个五字母英文单词。每次猜的词也必须在词表里；猜完每个字母标出颜色：绿色是位置对，黄色是词里有但位置不对，灰色是词里没有。重复字母按 Wordle 的规矩算。

## 文件

| 文件 | 说明 |
| --- | --- |
| `wordguess_core.rsn` | 词表、逐行解析、逐字评分、键盘状态、随机选题、每日挑战（日期换算、每日词、结果码的生成与校验、统计的记录与 JSON 读写）；纯逻辑，strict 模式 |
| `wordguess.rsn` | 渲染、主循环、命令行参数、每日挑战的画面与 `check`、统计文件、`fetch` 模式 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)，JSON 读写器在 [`../common/jsondoc.rsn`](../common/jsondoc.rsn)，HTTPS 客户端在 [`../common/https.rsn`](../common/https.rsn)；文本输入用其中的 `read_press` 和 `decode_char`。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test wordguess
$RAISIN build wordguess/wordguess.rsn -o /tmp/wordguess --cpu scalar
```

## 运行

生成的是 Linux x86-64 ELF。可玩模式需要终端：

```bash
scripts/play.sh /tmp/wordguess                  # 随机一题
scripts/play.sh /tmp/wordguess 42               # 从第 42 题开始
scripts/play.sh /tmp/wordguess 7 /tmp/mywords   # 用自己的词表
scripts/play.sh /tmp/wordguess daily            # 每日挑战：今天的词
scripts/play.sh /tmp/wordguess daily 2026-12-25 # 某一天的词
/tmp/wordguess daily check RWD-20261225-1-50510cd40af4   # 校验一个结果码，不用终端
scripts/play.sh /tmp/wordguess fetch 127.0.0.1 8443 words.example /list.txt <pin>   # 词表从 HTTPS 地址拉
/tmp/wordguess fetch 127.0.0.1 8443 words.example /list.txt <pin> list             # 只把拉到的词表打出来，不用终端
```

| 按键 | 作用 |
| --- | --- |
| A–Z，不分大小写 | 往当前行填字母，满 5 个为止 |
| Enter | 提交这一行。不足 5 个字母，或词不在词表里，就不提交，字母留着接着改 |
| Backspace | 删掉最后一个字母 |
| Esc | 退出 |

一局结束后（猜中，或 6 次用完）显示答案，按 N 或 Enter 换下一题。每日挑战只有一局，结束后按 Enter 或 Esc 离开。

参数：第一个数字是起始题号，从 1 数，超过词表长度就回绕；后面的题从词表里等概率随机选（[`../common/rng.rsn`](../common/rng.rsn) 的 PCG64，种子取自 `os::getrandom`）。不是数字的参数当词表文件读，每行一个词：恰好 5 个 A–Z 大写字母的行才算词，其余行跳过。不给文件就用内置词表。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 每日挑战

`daily` 一天一个词：把日期（1970-01-01 起的天数）当作 `stdlib::random` SplitMix64 的种子，从词表里选一个，所以同一天大家拿到的是同一个词，日期自己给时是那一天的词。日期范围 2000-01-01 到 9999-12-31，"今天" 取自 `os::realtime_sec()`。

结束后屏幕上给一个结果码，27 个字符：

```
RWD-20261225-1-50510cd40af4
    │        │ └─ 标签：HMAC-SHA256 的前 6 字节，小写十六进制
    │        └─ 猜中用了几次，0 表示没猜中
    └─ 日期
```

标签的密钥是那一天的词，内容是结果码里标签前面的部分。所以改过次数、换个日期、或改掉标签里任何一个字母，校验都过不了：`daily check <码>` 重新按日期算出那天的词，再算一遍标签来比对。校验不需要终端，结果打到 stdout：`wordguess daily 2026-12-25: won in 1, valid`；成立退出码 0，不成立 1，参数不对 2。用自定义词表玩出来的码，要用同一份词表才能校验（`daily check <码> <词表文件>`）。

这不是防伪：能运行游戏的人都能算出任意一个码。它的用处是分享成绩时不怕抄错，也没法随手把 4 次改成 2 次。

### 统计文件与一天一次

`daily` 后面给一个文件，今天的挑战就只能打一次，统计也记在这个文件里：

```bash
scripts/play.sh /tmp/wordguess daily .wordguess.json            # 今天的挑战，统计记在 .wordguess.json
scripts/play.sh /tmp/wordguess daily 2026-12-25 .wordguess.json  # 指定日期的挑战：照常能玩，不记统计
```

文件是 JSON，人能读：

```json
{"played":5,"won":4,"streak":1,"max":3,"dist":[1,0,1,1,0,1],"daily":"2026-12-29","tries":4}
```

`played`/`won` 是今天之前每日挑战的局数和胜数，`streak`/`max` 是当前和最长的连胜，`dist` 是 1 到 6 次猜中各有多少局；`daily` 和 `tries` 是最近一局的日期和结果（0 表示没猜中）。一局结束后统计写进文件，屏幕上结果码下面显示统计和分布条。再启动一次，如果文件里的日期就是今天，游戏不开终端，直接说明今天的挑战已经打过、结果如何，再给出那一局的结果码和统计，退出码 0。日期自己给的挑战不记也不拦。不是 JSON 对象、或没有 `played` 的文件当作没有统计；读进来超过 1 KB 的文件也当作不是自己的。
## 从 HTTPS 拉词表

`fetch` 不读文件，而是通过 TLS 1.3 从 `https://<host><path>` 下载词表，再照常玩：

```
wordguess fetch <ip> <port> <host> <path> <sha256-pin> [daily [YYYY-MM-DD] [statistics-file]] [number]
wordguess fetch <ip> <port> <host> <path> <sha256-pin> list
```

| 参数 | 说明 |
| --- | --- |
| `ip` | 服务器的 IPv4 地址（点分十进制）。地址只认 IP，不做域名解析 |
| `port` | 端口，1 到 65535 |
| `host` | 请求里的 `Host:` 和 SNI 里的名字，最多 253 个可见 ASCII 字符 |
| `path` | 以 `/` 开头的路径，最长 512 |
| `sha256-pin` | 服务器证书的 SHA-256，64 个十六进制字符（不分大小写），算的是证书 DER 的哈希，不是公钥的 |
| `daily [date] [statistics-file]` | 用拉到的词表玩每日挑战，规则同上，统计文件照旧 |
| `number` | 起始题号 |
| `list` | 把下载到的内容原样打到 stdout 并退出，不用终端；用来检查地址、证书和文件对不对 |

证书哈希这样算（以 OpenSSL 为例）：

```bash
openssl s_client -connect words.example:443 -servername words.example </dev/null 2>/dev/null \
  | openssl x509 -outform DER | sha256sum
```

握手由 `stdlib::crypto_tls13` 完成，所以只有它会的：TLS 1.3、`TLS_CHACHA20_POLY1305_SHA256`、X25519 密钥交换、ECDSA P-256 证书（其他曲线、RSA、Ed25519 的证书都不行，服务器要 X25519 的 HelloRetryRequest 也不行）。证书不按 CA 验，只比哈希：哈希对不上就什么也不收。HTTP 是 1.1 的 `GET`，带 `Connection: close`；回答可以是 `Content-Length` 的，也可以没有长度、以服务器关连接为止；`chunked` 不读，直接报错。整个拉取（连上算起）超过 15 秒放弃。词表读进 64 KB 的缓冲区，更大的文件报“太长”。

出问题时退出码 2，stderr 上是 `wordguess: fetch: ...`，常见几种：`the certificate is not the one pinned`（证书换了，或 pin 抄错了）、`connection refused`、`the server did not answer in time`、`the server did not answer the hello (...)`（对方不会 TLS 1.3，或证书不是 P-256）、`the server answered HTTP 404`、`the server sent alert 112`（SNI 对方不认）。

用自己的服务器试：

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout /tmp/key.pem -out /tmp/cert.pem -subj "/CN=words.local" -days 2
pin=$(openssl x509 -in cert.pem -outform DER | sha256sum | cut -d' ' -f1)
( cd / && openssl s_server -accept 8443 -cert /tmp/cert.pem -key /tmp/key.pem -tls1_3 -alpn http/1.1 -WWW -quiet ) &
/tmp/wordguess fetch 127.0.0.1 8443 words.local /tmp/words "$pin" list
```

（`s_server -WWW` 把 `/x` 当作当前目录下的 `x`，所以在 `/` 启动它。）

## 词表与测试

内置词表是 642 个常见的五字母英文单词，大写、按字典序、无重复。它是做这款游戏时整理的一份常用词表，不是标准词表；想换词，传一个自己的词表文件就行。

测试检查：词表格式（每行 5 个 A–Z，有序，不重复）；逐行解析对空行、长短行、小写行的处理；评分规则，含重复字母（`ERASE` 对 `EERIE`、`ALLEY` 对 `EELLS`）；键盘状态取各次猜测里最好的标记；随机题和题号都落在词表内；`fetch` 失败时的几种说法。每日挑战：日期与天数的互换（整个范围内每 997 天一个，含闰年和平年的 2 月 29 日）、日期文本的读写与拒绝、每日词在词表里且同一天不变、结果码与 Python 按同样方法算出的参考值一致、改过的码（次数、日期、标签首尾各一位）被拒、不合法的格式、换词表后的校验；界面把日期放进标题、结束后显示结果码、`check` 的各种说法；统计：连胜与分布的记法、文件写出去再读回来、带未知成员的文件、不是统计的文件、结束画面上的统计块、像日期却不是日期的参数。

```bash
$RAISIN test wordguess
```

退出码非零即有测试失败。
