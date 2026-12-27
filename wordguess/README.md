# Raisin Word Guess

终端猜单词（Wordle 式）。6 次机会猜一个五字母英文单词。每次猜的词也必须在词表里；猜完每个字母标出颜色：绿色是位置对，黄色是词里有但位置不对，灰色是词里没有。重复字母按 Wordle 的规矩算。

## 文件

| 文件 | 说明 |
| --- | --- |
| `wordguess_core.rsn` | 词表、逐行解析、逐字评分、键盘状态、随机选题；纯逻辑，strict 模式 |
| `wordguess.rsn` | 渲染、主循环、命令行参数 |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)；文本输入用其中的 `read_press` 和 `decode_char`。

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
```

| 按键 | 作用 |
| --- | --- |
| A–Z，不分大小写 | 往当前行填字母，满 5 个为止 |
| Enter | 提交这一行。不足 5 个字母，或词不在词表里，就不提交，字母留着接着改 |
| Backspace | 删掉最后一个字母 |
| Esc | 退出 |

一局结束后（猜中，或 6 次用完）显示答案，按 N 或 Enter 换下一题。

参数：第一个数字是起始题号，从 1 数，超过词表长度就回绕；后面的题随机。不是数字的参数当词表文件读，每行一个词：恰好 5 个 A–Z 大写字母的行才算词，其余行跳过。不给文件就用内置词表。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，游戏直接退出并提示。

## 词表与测试

内置词表是 642 个常见的五字母英文单词，大写、按字典序、无重复。它是做这款游戏时整理的一份常用词表，不是标准词表；想换词，传一个自己的词表文件就行。

测试检查：词表格式（每行 5 个 A–Z，有序，不重复）；逐行解析对空行、长短行、小写行的处理；评分规则，含重复字母（`ERASE` 对 `EERIE`、`ALLEY` 对 `EELLS`）；键盘状态取各次猜测里最好的标记；随机题和题号都落在词表内。

```bash
$RAISIN test wordguess
```

退出码非零即有测试失败。
