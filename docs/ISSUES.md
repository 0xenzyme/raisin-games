# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

| Issue | 现象 | 游戏侧现状 |
| --- | --- | --- |
| [#23](https://github.com/weiyangzen/raisin/issues/23) | `ensures` 不能提及 `inout` 参数（`E_CONTRACT_UNSUPPORTED`）；`inout` 调用之后，调用方忘掉该结构体的全部字段事实。上游计划在 v0.11 支持 | 持有棋盘的结构体，方法仍是 `@verify(checked)`。#12、#21 的修复因此只用在测试和探针里 |
| [#26](https://github.com/weiyangzen/raisin/issues/26) | 同一个乘积只记第一条下界：`requires(a.len >= w * h) requires(b.len >= w * h)` 的第二条不参与证明 | 多块同形网格的棋盘正好踩中。绕法：第二块写等长约束 `requires(b.len == a.len)` |
| [#27](https://github.com/weiyangzen/raisin/issues/27) | 整数转换丢失范围：`if nx >= (t.len as i64) { return; }` 之后 `t[nx as u64]` 仍证不出。同一个值转两次，第二次也不受第一次的守卫约束（评论补的） | 带符号的邻居坐标（`step`、`undo`、`neighbor`）及其调用方保持 `@verify(checked)`；转换结果先绑定再用（数独的 `search`） |
| [#28](https://github.com/weiyangzen/raisin/issues/28) | 带载荷的枚举不能写 `==`、`!=`，连和不含载荷的变体比较也报 `E_BINOP_INVALID_TYPE` | 用 `match`。见下面“语言上要注意的写法” |
| [#29](https://github.com/weiyangzen/raisin/issues/29) | 偏移下标证不出来：`requires(t.len >= start + 5u64)` 只推出 `start < t.len`，`t[start + 1u64]` 报 `E_ARITH_OVERFLOW` 和 `E_BOUNDS_UNPROVEN`。运行时守卫没用，带减法的契约（`t.len - start >= 5u64`）是 `E_CONTRACT_UNSUPPORTED`，两个变量相减做下标（`t[i - lo]`）也证不出。减字面量可以。同偏移的子切片还丢长度关系（评论补的）：`b.len >= a.len` 下 `f(a[i..], b[i..])` 证不出被调方的 `b.len >= a.len`，常量偏移可以 | 先取子切片，按子切片的长度守卫，再在子切片里下标（猜单词的 `part` 加 `same_text`）；差值下标先绑定再守卫；被调方的长度条件各写各的，不写相对关系（打砖块的 `hit_brick`） |
| [#30](https://github.com/weiyangzen/raisin/issues/30) | 由标志控制的循环里，守卫下修改的计数器回到循环头就被放宽到整个范围：`while go { f(n); if n < 5u64 { n = n + 1u64; } }` 证不出 `f` 的前置条件。语言里没有写循环不变量的地方 | 守卫写成 `while` 条件、循环头夹一次，或改成提前 `break`/`return`。猜单词的 `render` 自己把 `rows` 夹到 `TRIES` 以内 |
| [#31](https://github.com/weiyangzen/raisin/issues/31) | 同一个常量乘积 `A * B` 算两次，第二次只知道在 `[0, A * B]` 里：两次 `alloc_slice(A * B)` 的第二块没有可证的长度 | 把乘积定义成 `const`（猜单词的 `HISTORY_LEN`），或者写字面量 |
| [#32](https://github.com/weiyangzen/raisin/issues/32) | `&&`、`||` 的短路中间块排在分支块后面，证明器按块编号把 `mid → then` 这条前向边当成回边做 widening：循环里 `if a < n && k < n { a = a + 1u64; }` 报 `E_ARITH_OVERFLOW`；这种循环的出口汇合还会把没变过的参数的上界放宽没了 | 循环里会变的计数器用 `+%`、`-%`；`search` 主循环开头一句永远为假的 `if size > MAX_SIZE { return 0u64; }` 把 `size` 的范围找回来。嵌套 `if` 也行 |
| [#33](https://github.com/weiyangzen/raisin/issues/33) | 乘积带切片长度上界时，区间被换成 `[0, 2^48]`：`requires(g.len >= size * size) requires(size <= 16u64)` 下 `(size * size) - 1u64` 报 `E_ARITH_OVERFLOW`，去掉切片那条契约就能过 | 用 `-%`（数独的 `dig`） |
| [#34](https://github.com/weiyangzen/raisin/issues/34) | `!= 0u64` 的守卫不变成 `> 0u64`：满足不了 `requires(v > 0u64)`，`y == 0u64 \|\| t[y -% 1u64]` 也证不出；`> 0u64`、`< 1u64` 可以。等值守卫也不给下界（评论补的）：`if hits == 0u8 { return; }` 之后 `hits - 1u8` 仍报 `E_ARITH_OVERFLOW ... [-1, 254]` | 守卫一律写 `> 0u64` / `< 1u64`（数独的 `search`、`count_solutions`，打砖块的 `hit_brick`；扫雷的 `stuck` 还是 `@verify(checked)`） |
| [#35](https://github.com/weiyangzen/raisin/issues/35) | `E_ARITH_OVERFLOW` 指到 `fn` 那一行而不是表达式，区间里把 `Interval::TOP` 当数字打出来；`E_PRECONDITION_UNPROVEN` 不说是哪条 `requires` | 没有绕法：逐个注掉定位 |
| [#36](https://github.com/weiyangzen/raisin/issues/36) | 浮点转整数没有区间：`let cx: u64 = x as u64;`（`x: f32`）之后 `if cx < 16u64 { buf[cx] }` 报 `E_BOUNDS_UNPROVEN`，`x` 是整数时同样的守卫能过。`prover.rs:3571-3586` 的 `Cast` 只给整数→整数插区间 | 经过带 `ensures(result < n)` 的函数，契约里的上界由函数内的守卫证出（打砖块的 `cell_of`） |
| [#37](https://github.com/weiyangzen/raisin/issues/37) | 向量比较没有后端：`v8f32` 的 `<`、`<=`、`==` 前端接受、strict 可证，但 `--cpu avx2` 和 `avx512` 都报 `F17: unsupported AVX2 SimdBin (F32, CmpLt)`，`raisin test` 的 codegen 检查失败；`>`、`>=`、`!=` 是 `E_SIMD_UNSUPPORTED_OP`；`--cpu scalar` 不接受任何 `simd::*` 指令 | 碰撞用 `fast_min`/`fast_max` 算穿透深度、`hmax` 归约（打砖块的 `block_depth`）；游戏只能 `--cpu avx2` 构建 |
| [#38](https://github.com/weiyangzen/raisin/issues/38) | `stdlib::math` 没有 f32 的 `sqrt`、`floor`、三角函数（只有 `lerp_f32`、`clamp_f32`、一个 f64 判别式） | 13 个方向的查表函数（`dir_sin`、`dir_cos`），`x as u64` 当 floor |
| [#39](https://github.com/weiyangzen/raisin/issues/39) | `const` 切片只能是字符串：`const T: Slice<f32> = [0.0f32, 0.5f32];` 是 `E_PARSE_EXPR` | 浮点查表写成逐个 `if` 的函数 |

#29–#31 是做猜单词时在 v0.10 上撞到的，#32–#35 是做数独时撞到的，#36–#39 是做打砖块时撞到的，issue 里都带了 `platform/raisin_core/src/mir.rs`、`platform/raisin_prove_opt/src/prover.rs` 或 `targets/x86_backend/raisin_x86/src/lower_x86.rs` 的位置。#32 另外在一份临时副本里验证过修法：把 `prover.rs` 里按块编号判回边的 `si <= bi` 换成按支配关系判，所有复现通过，必须拒绝的反例仍被拒绝。

## 已解决

### v0.10（`cf71156`）

#22 在提交当天就修了。2026-12-26 用 14 个矩阵用例（切片参数与函数返回的切片 × 六种比较 × 经由局部变量）复查，全部可证，真正的反例（`len == 5` 取 `s[11]`、`len == 12` 取 `s[12]`）仍被拒：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#22](https://github.com/weiyangzen/raisin/issues/22) | 对切片长度的守卫只有 `<` 和 `>=` 被用上；v0.9 还丢了 v0.8 能证的调用结果情形 | 六种比较都能用，`let n: u64 = s.len;` 之后再判断也行。推箱子测试改回 `if full.len != 12u64 { return 2u64; }` |

v0.10 还顺带修了两条我们记下但没提的：内联的负数字面量现在有区间（`return -1i64` 能证 `ensures(result < 0i64)`，`f(-5i64)` 能满足 `requires(k < 0i64)`）；`a % b`、`a / b` 不超过 `a` 也能证了。v0.10 同时带来一条破坏性变更，见 #28。

### v0.9（`50bc2ae`）

我们提的 #10–#21 都在 v0.9 解决。2026-12-26 用 v0.8（`0c62cec`）和新版逐个重跑原始复现（RefEval、Linux x86-64 原生、机器码），并补了“必须仍然拒绝”的反例，没有发现放行不该放的。游戏已改回正式 API：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#10](https://github.com/weiyangzen/raisin/issues/10) | 没有 `main` 时 `raisin build` 仍然成功，ELF 调用排在最前的函数 | `raisin build`（非 `--emit obj`）和 `raisin run` 报 `E_NO_MAIN`；`raisin check`、`--emit obj`、`raisin test` 照常接受没有 `main` 的模块 |
| [#11](https://github.com/weiyangzen/raisin/issues/11) | `requires(...)` 里的常量表达式被证明器静默忽略 | 契约里直接写常量表达式，如 `requires(file.len >= LEVEL_CAP *% 8u64)`；翻译不了的形状报 `E_CONTRACT_UNSUPPORTED`，不再静默丢弃 |
| [#12](https://github.com/weiyangzen/raisin/issues/12) | strict 模式证不了运行时宽度的 `t[y * cols + x]` | `requires(t.len >= w * h) requires(x < w) requires(y < h)` 证明 `t[y * w + x]` 和 `t[y *% w +% x]`。契约里的符号 `*%` 被拒，要写 `*` |
| [#13](https://github.com/weiyangzen/raisin/issues/13) | `--cache-dir` 的缓存 key 不含编译器版本 | key 含编译器指纹、包版本、优化级别、CPU 特性和 `--symbols`，可以放心用 `--cache-dir` |
| [#14](https://github.com/weiyangzen/raisin/issues/14) | `&&`、`\|\|` 不短路，右边的读取照样执行，越界即 trap | 正常写 `if j == self.cells() \|\| self.open[j] == OPEN`；strict 模式也把左侧当守卫 |
| [#15](https://github.com/weiyangzen/raisin/issues/15) | `raisin test` 不说测试为什么 trap，编译错误只打印 Debug 结构 | FAIL 行带 trap 原因；编译错误带源码行和插入符，每个只打一遍 |
| [#16](https://github.com/weiyangzen/raisin/issues/16) | `ensures(...)` 调用方用不上；返回常量时自己也证不过 | 调用方能用 `ensures`：扫雷的 `clamp` 写上 `ensures(result >= lo) ensures(result <= hi)`，`RingBuf::new` 的 `cap > 0` 直接证出。也支持 `result.len == n` |
| [#17](https://github.com/weiyangzen/raisin/issues/17) | RefEval 递归上限 64 层，递归代码没法用 `raisin test` 回归 | 递归可以跑在 `raisin run --ref` 和 `raisin test` 里；默认上限 8192，`--recursion-limit N` 可调 |
| [#18](https://github.com/weiyangzen/raisin/issues/18) | `const` 的类型标注不检查 | `const` 和 `let` 一样检查：类型不符是 `E_TYPE_MISMATCH`，越界是 `E_LIT_OVERFLOW`，错误指在声明处 |
| [#19](https://github.com/weiyangzen/raisin/issues/19) | O2/O3 误编译：比较得到的 bool 第二次读是没写过的寄存器 | 直接用 bool 标志，如 `let has_file: bool = path_len > 0i64;`；O0、O2、O3 都对 |
| [#20](https://github.com/weiyangzen/raisin/issues/20) | strict 模式证不了常量起点的尾部子切片 | `requires(s.len >= 12u64)` 下 `s[6..]`、`s[6..s.len]` 直接可证 |
| [#21](https://github.com/weiyangzen/raisin/issues/21) | 契约里不能写结构体字段 | `requires(x < self.w) requires(self.w * self.h <= self.cells.len)` 可写，方法体在 strict 模式下可证。`inout` 方法的调用方见 #23 |

### v0.4（`b62b68f`）

我们提的 #1–#5 在 v0.4 解决，2026-12-25 复查实测后，游戏已改回正式 API：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#1](https://github.com/weiyangzen/raisin/issues/1) | `os::*` 没有单调时钟、超时读 stdin、termios/ioctl | [`common/term.rsn`](../common/term.rsn)：`os::monotonic_ms()` 计时，`os::stdin_read_timeout()` 阻塞等键，`os::stdin_raw()` 切 raw 模式，`os::getrandom()` 取种子 |
| [#2](https://github.com/weiyangzen/raisin/issues/2) | `inout` 标量参数不写回，也不报错 | 渲染游标用 `pos: inout u64` |
| [#3](https://github.com/weiyangzen/raisin/issues/3) | `raisin test` 不把 `@test fn -> u64` 的非零返回当成失败 | 只看 `raisin test` 的退出码；为此复制的 `selftest.rsn` 已删除 |
| [#4](https://github.com/weiyangzen/raisin/issues/4) | 跨模块同名 `const` 报 `E_DUP_CONST` | 常量按模块隔离，不需要再回避同名 |
| [#5](https://github.com/weiyangzen/raisin/issues/5) | `stdlib::` 依赖 CWD / 入口文件向上查找 `stdlib/` | 在任意目录调用编译器；要指定时用 `--stdlib` 或 `RAISIN_STDLIB` |

## 还没提上游的

下面这些都有最小复现，都不挡游戏运行。2026-12-26 复查时列给过用户，当时只提了其中两条（#22、#23）；其余留在这里，下次撞上再提。

### 复查扫雷、推箱子时看到的

2026-12-26 拿扫雷的 `Board` 和推箱子的 `Level` 逐个方法试了 strict 模式。字段契约本身好用：`Level` 的 `idx`、`wall`、`goal`、`has_box`、`solved`、`stuck`、`box_fingerprint` 和 `Board` 的 `idx`、`mine_at`、`mine_count`、`hidden_safe`、`reset` 都能证过。但方法一带上 `requires`，同文件里就有 20 处调用点证不过（#23），所以棋盘方法暂不切换。剩下的方法卡在 #26、#27 和下面几处：

- 循环上界经由辅助函数时和乘积无关：`0..self.cells()` 证不出，要写成 `0..(self.cols *% self.rows)`。
- 契约里变量乘字面量（`requires(t.len >= w * 2u64)`）是 `E_CONTRACT_UNSUPPORTED`，`w + 2u64` 则可以。把乘积定义成 `const` 能绕开。
- `requires(i < w * h)`（变量和乘积比较）也是 `E_CONTRACT_UNSUPPORTED`，只有 `len >= w * h` 这种形状受支持。
- 契约里不回绕的常量表达式溢出 u64 时不报错：`requires(t.len >= H * 4u64)`（`H` 为 2^62）被折成 2^64，函数变得不可调用，调用处只报 `E_PRECONDITION_UNPROVEN`。同一个表达式写在 `const` 里是 `E_LIT_OVERFLOW`，写在函数体里是 `E_ARITH_OVERFLOW`。

## 用这些 API 时注意

- `os::stdin_raw` 只关了 ICANON 和 ECHO，ISIG 还开着。Ctrl-C 杀掉游戏后终端仍是 raw，所以 `scripts/play.sh` 保留恢复终端的 trap。
- stdin 不是终端时 `os::stdin_raw(true)` 返回 `-25`（ENOTTY）。游戏要检查返回值并退出；否则 `os::stdin_read_timeout` 会立即返回 0，主循环空转。
- `os::read_file` 装不下时截到缓冲区大小，返回值正好等于 `buf.len` 时分不清“正好装满”和“被截断”。猜单词把它当过长处理，退出码 2。
- 方向键是 `ESC [ X` 三个字节。`read_press` 每次只取一个字节，读到 ESC 后会再等一小会儿（`ESC_WAIT_MS`）：连发的按键逐个解码，单独的 ESC 才是一个键。
- 函数返回的 `Slice<u8>` 和 `inout` 切片一起传参前要 `disjoint_check(a, b);`，直接写字面量则不用。
- `raisin build` 现在要求入口模块有 `main`。只有 `@test` 的模块用 `raisin test` 跑；要原生产物就加 `--emit obj`。
- 契约检查器只认几种形状，其余都报 `E_CONTRACT_UNSUPPORTED`。能写的：切片长度和“变量加减字面量或具名常量”比较（`t.len >= a + 5u64`、`a + 5u64 <= t.len`）；两个变量相等（`a == b`、`a == t.len`）；纯常量表达式（`*` 和 `*%` 都行）；二维表的形状 `t.len >= w * h` 配 `x < w`、`y < h`。不能写的：带变量的 `*`（连 `w * 8u64` 也不行）、两个变量相加减、`==` 或 `<` 里带算术、带变量的回绕运算。能写的 `t.len >= a + 5u64` 也只推出 `a < t.len`，见 #29。
- `@verify(checked)` 的函数也要在调用处证明被调方的 `requires`。循环里会变的计数器（行数、已输入的字母数）证不了，要么让被调方自己夹住（#30），要么用精确的等值判断，比如 `if typed_len != WORD_LEN { ... } else { typed[0..typed_len] }`。
- 按值传的 `MutSlice` 参数（不带 `inout`）再转交给别的函数的 `inout` 参数时，和旁边的 `Slice` 参数算可能别名，报 `E_ALIAS_EXTERN_UNCHECKED`。把这些参数也声明成 `inout` 就不用 `disjoint_check`。
- 契约里不能调用函数：`requires(least <= givens_target(9u64, level))` 是 `E_CONTRACT_UNSUPPORTED`，哪怕是 strict 模式下能证的纯函数。
- RefEval 对每个测试有步数上限，超了报 `step limit exceeded in RefEval`，要 21 秒左右。数独只测 16x16 的简单档就是这个原因；原生代码上同一件事是几毫秒。
- `raisin check` 一个文件时，有一处类型错误（比如 `E_RET_TYPE_MISMATCH`）就整个文件不跑证明，其它函数看起来像是通过了。探针文件里要先清掉类型错误再看证明结果。
- 用 `simd::*` 的程序要 `--cpu avx2` 构建（打砖块）；`raisin test` 会把它交叉编译到 Avx2 和 Avx512 两个目标，两个都得过。向量比较 `v8f32 < v8f32` 过不了这一关（#37）。
- SIMD 循环的证明靠 `requires(a.len >= n_vec + 8u64)` 配 `for i in 0..n_vec step 8`：证明器只知道 `i < n_vec`，所以切片要比实际用的多 8 个元素（砖 48 块分配 56，粒子 256 个分配 264）。
- 向量里取一个标量没有指令，只能 `simd::store` 到切片再读；`simd::select` 只有 AVX-512 目标有，`simd::ieee_min`/`ieee_max` 后端没有降级。
- `fma` 和 `a * b + c` 的舍入不同：拿 SIMD 核和标量算式对比的测试要用容差（打砖块的粒子测试）。
- 标量浮点在 strict 模式下没有额外要求：`+ - * /`、取负、比较、`u64 as f32`、`f32 as u64`、`f32 as f64`、结构体里的 `f32` 字段、`inout` 结构体参数都能直接写；只有浮点转出来的整数当下标要过 `cell_of` 这样的函数（#36）。
- `if hits == 0u8 { return; }` 这种等值守卫不给后面的算术提供下界，要写 `< 1u8`（#34 的评论）。

## 语言上要注意的写法

这些是语言本身的规矩，没有提 issue，但报错信息不太直白：

- `by` 是关键字，不能当变量名。
- 关联函数要写成 `RingBuf::<u64>::new(...)`；`RingBuf<u64>::new(...)` 是语法错误。
- 泛型只接受基础类型（`E_GENERIC_CONSTRAINT`）：没有 `Option<枚举>`、`ArenaBuf<结构体>`。"可能是某个枚举"的返回值改用 `inout` 参数加 `bool` 返回值。
- `str::str_fmt_u64` 要求 `dst.len >= 24`，每个调用方都要在自己的 `requires` 里重述，否则 `E_PRECONDITION_UNPROVEN`。
- 被调方的 `requires` 在调用处一律检查，调用方是 `@verify(checked)` 也不例外。
- `RingBuf::push` 带 `@must_use`，返回值要接住，或者写 `let _ = ...`。
- 带载荷的枚举（只要有一个变体带数据）不能写 `==`、`!=`，和单元变体比较也不行（`E_BINOP_INVALID_TYPE`，见 #28）；用 `match`。v0.10 之前这个写法能编译，但 RefEval 里恒为“相等”，`x != Action::Quit` 这样的测试行在 macOS 上一直是空转的。
- 会改的绑定必须写 `let mut`（`E_IMMUT_ASSIGN`）。
- `if` 不能当表达式：`let x = if c { a } else { b };` 是 `E_PARSE_EXPR`，要写成带 `return` 的函数。
- `const` 切片只能是字符串字面量（`Slice<u8>`），没有 `[a, b, c]` 形式的列表字面量（#39）。
- 字符串字面量不能靠相邻拼接（解析错误），`const` 切片也不能用 `+` 拼起来。字面量里可以直接写真实换行：猜单词的多行词表就是一个跨行的 `Slice<u8>` 字面量。
- strict 模式下从偏移处读切片，先取子切片再按它的长度守卫（#29）。
- 等值守卫会代进契约：`if size == 4u64 { f(g, size); }` 能证出 `f` 的 `requires(g.len >= size * size)`，`if size > 16u64 { return; }` 之后 `size` 的区间是 `[..., 16]`，嵌套在 `||` 里也行（2026-12-27 做数独时确认）。
- 运行时尺寸的二维表：`requires(t.len >= w * h) requires(x < w) requires(y < h)` 能证 `t[y * w + x]` 和 `for i in 0..(w * h)`，`w` 和 `h` 是同一个变量也行。同一个乘积只能这样出现在一个切片上（#26），其余切片写 `requires(o.len == t.len)`。从切片里读出来的值当下标要带运行时守卫，比如 `if p >= cells { continue; }`。

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
