# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

| Issue | 现象 | 游戏侧现状 |
| --- | --- | --- |
| [#10](https://github.com/weiyangzen/raisin/issues/10) | 没有 `main` 时 `raisin build` 和 `raisin check` 仍然成功，生成的 ELF 会调用排在最前的函数 | 只有 `@test` 的模块不要拿去 build；可玩主路径靠 `scripts/linux-smoke.sh` 核对产物 |
| [#11](https://github.com/weiyangzen/raisin/issues/11) | `requires(...)` 里的常量表达式（`COLS * ROWS`、`2u64 * CELLS`）被证明器静默忽略，写成单个常量名或字面量才生效 | core 模块用 `@verify(checked)`；要写 `requires` 时先把表达式定义成一个 `const` |
| [#12](https://github.com/weiyangzen/raisin/issues/12) | `strict` 模式证不了运行时宽度的二维下标 `t[y * cols + x]` | 棋盘类代码用 `@verify(checked)` |
| [#13](https://github.com/weiyangzen/raisin/issues/13) | `--cache-dir` 的缓存 key 不含编译器版本，升级编译器后会返回旧编译器的产物 | 不使用 `--cache-dir` |
| [#14](https://github.com/weiyangzen/raisin/issues/14) | `&&`、`||` 不短路，`i < n && a[i] == x` 右边的读取照样执行，越界即 trap | 守卫用嵌套 `if`，不把切片读取放在 `&&`、`||` 右侧 |
| [#15](https://github.com/weiyangzen/raisin/issues/15) | `raisin test` 不说测试为什么 trap，编译错误只打印 Debug 结构 | 测试 trap 时用 `raisin run <file> --ref` 跑同样的调用拿原因 |
| [#16](https://github.com/weiyangzen/raisin/issues/16) | `ensures(...)` 调用方用不上；返回常量时自己也证不过 | 需要的事实（如 `RingBuf::new` 的 `cap > 0`）在调用处用显式检查重述 |
| [#17](https://github.com/weiyangzen/raisin/issues/17) | RefEval 的递归调用上限是 64 层，递归写法在 `raisin run --ref` 和 `raisin test` 里 trap | 递归算法写成循环加显式队列（扫雷漫延用 `RingBuf`）；macOS 上只跑 RefEval，递归代码没法用 `raisin test` 回归 |
| [#18](https://github.com/weiyangzen/raisin/issues/18) | `const` 的类型标注不检查：`const X: u64 = b"xy";` 能编译，`const X: u8 = 300;` 截断成 44 | 还没撞上；常量标注按字面量的真实类型写，不指望标注做转换 |
| [#19](https://github.com/weiyangzen/raisin/issues/19) | O2/O3 误编译：比较得到的 bool 第一次用在 `if` 里时，后端把比较融进分支、不再给 bool 赋值，之后再用它读到的是没写过的寄存器 | 要判断多次的条件在每个 `if` 处直接写比较（如 `path_len > 0i64`），或用 `u64` 标志。`--opt O0` 下正确；macOS 上的 `raisin test` 发现不了，靠 `scripts/linux-smoke.sh` |
| [#20](https://github.com/weiyangzen/raisin/issues/20) | strict 模式证不了常量起点的尾部子切片：`requires(s.len >= 12u64)` 下 `s[6..]`、`s[6..s.len]` 报 `E_SUBSLICE_BOUNDS_UNPROVEN` | 尾部子切片写上字面量上界（`full[6..12u64]`），或起点用变量并加守卫 |
| [#21](https://github.com/weiyangzen/raisin/issues/21) | 契约里不能写结构体字段：`requires(self.w > 0u64)` 报 `E_CONTRACT_UNSUPPORTED` | 持有棋盘的结构体，其方法一律 `@verify(checked)` |

## 已解决

我们提的 #1–#5 都在上游 v0.4（`b62b68f`）解决，2026-12-25 复查实测后，游戏已改回正式 API：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#1](https://github.com/weiyangzen/raisin/issues/1) | `os::*` 没有单调时钟、超时读 stdin、termios/ioctl | [`common/term.rsn`](../common/term.rsn)：`os::monotonic_ms()` 计时，`os::stdin_read_timeout()` 阻塞等键，`os::stdin_raw()` 切 raw 模式，`os::getrandom()` 取种子 |
| [#2](https://github.com/weiyangzen/raisin/issues/2) | `inout` 标量参数不写回，也不报错 | 渲染游标用 `pos: inout u64` |
| [#3](https://github.com/weiyangzen/raisin/issues/3) | `raisin test` 不把 `@test fn -> u64` 的非零返回当成失败 | 只看 `raisin test` 的退出码；为此复制的 `selftest.rsn` 已删除 |
| [#4](https://github.com/weiyangzen/raisin/issues/4) | 跨模块同名 `const` 报 `E_DUP_CONST` | 常量按模块隔离，不需要再回避同名 |
| [#5](https://github.com/weiyangzen/raisin/issues/5) | `stdlib::` 依赖 CWD / 入口文件向上查找 `stdlib/` | 在任意目录调用编译器；要指定时用 `--stdlib` 或 `RAISIN_STDLIB` |

## 用这些 API 时注意

- `os::stdin_raw` 只关了 ICANON 和 ECHO，ISIG 还开着。Ctrl-C 杀掉游戏后终端仍是 raw，所以 `scripts/play.sh` 保留恢复终端的 trap。
- stdin 不是终端时 `os::stdin_raw(true)` 返回 `-25`（ENOTTY）。游戏要检查返回值并退出；否则 `os::stdin_read_timeout` 会立即返回 0，主循环空转。
- 方向键是 `ESC [ X` 三个字节。`read_key` 每次只取一个字节，在只读到 ESC 时会再等一小会儿：连发的按键逐个解码，单独的 ESC 才是退出。
- 函数返回的 `Slice<u8>` 和 `inout` 切片一起传参前要 `disjoint_check(a, b);`，直接写字面量则不用。

## 语言上要注意的写法

这些是语言本身的规矩，没有提 issue，但报错信息不太直白：

- `by` 是关键字，不能当变量名。
- 关联函数要写成 `RingBuf::<u64>::new(...)`；`RingBuf<u64>::new(...)` 是语法错误。
- 泛型只接受基础类型（`E_GENERIC_CONSTRAINT`）：没有 `Option<枚举>`、`ArenaBuf<结构体>`。"可能是某个枚举"的返回值改用 `inout` 参数加 `bool` 返回值。
- `str::str_fmt_u64` 要求 `dst.len >= 24`，每个调用方都要在自己的 `requires` 里重述，否则 `E_PRECONDITION_UNPROVEN`。
- 会改的绑定必须写 `let mut`（`E_IMMUT_ASSIGN`）。
- 编译不过时用 `raisin check <file>` 看格式化的诊断（见 #15）。

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
