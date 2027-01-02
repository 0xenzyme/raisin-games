# 已知语言问题

做游戏时撞上的问题记在这里。上游状态以 [weiyangzen/raisin issues](https://github.com/weiyangzen/raisin/issues) 为准。每次同步编译器后复查本页。

## 仍开放

没有。我们提的 #57–#62 在 2027-01-02 被维护者全部关闭（v1.4 的 `db8b37d` 修 #60–#62，v1.5 的 `6d04ce6` 修 #57–#59），2027-01-03 同步到 `9312d46` 后逐条重跑原始复现全部通过，反例仍被拒，游戏已改回正式 API，见「已解决 / v1.4–v1.6」。上一轮的 #49–#56 在 v1.0.1 关闭，见下面。

另外一条还没有的：契约里说不出“这个 `inout` 字段没有变”。`ensures` 现在能写 `inout` 参数和结构体字段的后置状态（#23 修的），但没有 `old(...)`，`load_level` 这种不碰某个字段的函数就没法告诉调用方“`tally.level` 还是进来时的值”，打砖块的测试只好在调用后再设一次。没提上游：一行就能绕开，等真的卡住再说。v1.5 的证明器大改（`FpInterval`、`SubRel`）之后没有回头试它是否还这样。

## 已解决

### v1.4–v1.6（`db8b37d`、`6d04ce6`、`9312d46`，v1.4-usage / v1.5-occam / v1.6-blas-roofline）

2027-01-03 同步。中间还有 Wave-25 的 `db7c4ef`（用量账本内核）和 Wave-27 的 `9312d46`（BLAS roofline 与 x86-64 代码生成大改），和游戏直接相关的只有修 issue 的两个提交。维护者关闭了 #57–#62，我们逐条重跑原始复现：#59 的 `off + len` 形状通过（`buf[off + len]`、`i <= len` 的循环、没有守卫的调用处三个反例仍报 `E_BOUNDS_UNPROVEN` / `E_PRECONDITION_UNPROVEN`）；#60 的哨兵三次不变、#61 的父线程 `t` 三次保持，上游自己的 `tests/v140/test_issue60_61_thread_clone_frame.rsn` 原生三次退出码 0；#62 的 `import stdlib::blas` 空测试在 avx2 上 `NativeTest=3 Skipped=0`，`stdlib/random.rsn` 同样，`blas.rsn` 明说 `Skipped=9`，README 那条 `raisin test stdlib --diff --cpu auto` 在 Rosetta 容器里 PASS（`RefTest=231 NativeTest=348 Skipped=114`，C-ABI 探针 `ABI=24`、`GuardPage=120` 也过了）；#57/#58 的包装函数不带夹子就能证，反例（去掉 `requires(n > 0)`、去掉窄化守卫、`x < 0.0` 这种放过 NaN 的守卫）仍报 `E_POSTCONDITION_UNPROVEN`。全部 24 个文件的原生差分（`scripts/linux-native-test.sh`）第一次跑通：scalar 和 avx2 上 `NativeTest` 都等于两倍 `RefTest`。

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#57](https://github.com/weiyangzen/raisin/issues/57) | `stdlib::random` 的采样函数没有契约 | `integers_u64` 带 `ensures((hi <= lo && result == lo) || (result >= lo && result < hi))`，`uniform01` 带 `ensures(result >= 0.0 && result < 1.0)`。`common/rng.rsn` 的 `below` 就是 `return random::integers_u64(rng, 0u64, n);`，靠自己的 `requires(n > 0u64)` 把 `hi <= lo` 那支排除掉；`shuffle_u64` 没加 `requires`，改成内部把 `n` 夹到 `arr.len` |
| [#58](https://github.com/weiyangzen/raisin/issues/58) | 契约里不能有浮点比较 | 证明器有了四态的 `FpInterval`（`lo`、`hi`、`can_be_nan`、`can_be_neg_zero`）。`dice::unit` 写 `ensures(result >= 0.0f32 && result < 1.0f32)`，函数体只剩窄化那一道守卫 `if !(f < 1.0f32) { return 0.5f32; }`（`f64` 里刚小于 1 的数窄到 `f32` 会变成 1.0）。有序比较的规矩照旧：`if !(x >= 0.0f32) { ... }` 之后才有 `x >= 0.0f32`，`if x < 0.0f32 { ... }` 之后没有（NaN 两边都假） |
| [#59](https://github.com/weiyangzen/raisin/issues/59) | `requires(off + len <= buf.len)` 证不出 `buf[off + i]` | `SubRel` 带上不回绕的守卫之后能证了（`prover.rs`，Lean 里 `v26_subrel_guard_sound`）。`common/https.rsn` 的 `(from, to)` 写法没改，照样好用 |
| [#60](https://github.com/weiyangzen/raisin/issues/60) | 子线程的 `rsp` 高出所给栈顶 0x20 | `ThreadClone` 把调用者的栈帧 `[rbp - frame_size, rbp)` 拷到栈切片的顶端，`child_rsp = ((ptr + len) & !15) - 16 - frame_size`，栈切片之外一个字节都不碰。`gomoku/gomoku.rsn` 的 `THINK_SLACK` 删了，arena 就开 `THINK_STACK` |
| [#61](https://github.com/weiyangzen/raisin/issues/61) | 子线程和父线程共用发起 spawn 的栈帧 | 子线程 `rbp = rsp + frame_size` 指向自己那份帧拷贝，局部的溢出各写各的。`spawn_thinker` 并回 `start_thinking`，`job[5]` 的「启动了」握手删了（`job` 缩到 5 格）；子线程在 `if t == 0i64` 里调 `think_job` 然后 `thread_exit` |
| [#62](https://github.com/weiyangzen/raisin/issues/62) | 没有 AVX-512 的 CPU 上，导入 `stdlib::blas` 的模块一个原生测试都不跑、也不说 | 测试器按每个 `@test` 可达的函数算最宽的 SIMD（`reachable_max_simd_bytes`），汇总行多了 `Skipped=`，`--json` 多了 `native_skipped`/`skipped_details`，每个跳过有一行 `SKIP:`；`stdlib::random` 的 `multivariate_normal` 改成内联的 14 行标量 Cholesky，不再经过 `linalg_factor` → `blas`。我们的游戏在 avx2/scalar 上原生测试都回来了 |

### v1.0.1（`fbc1351`，随 v1.3-arm64 `99ee4d5` 一起同步）

2026-12-30 同步。维护者以 Wave-21 一次关闭了 #49–#56（`verify/waves/wave21_v101_issue_closure.json`），我们逐条重跑原始复现全部通过，反例仍被拒（#49 假的后置条件报 `E_POSTCONDITION_UNPROVEN`，#50 的 `len == 5` 之后 `wire[0]` 仍拒，#51 的 `v < 300` 之后 `v >> 4` 仍拒，#52 第 21 个假前置条件仍拒，#53 没有 `at <= len` 的 `!=` 守卫仍拒，#56 无界的和仍报 `E_ARITH_OVERFLOW`）。证明器还多了 10 条静态证明（Theorems 392 → 402）。

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#49](https://github.com/weiyangzen/raisin/issues/49) | `inout` 结构体在 `if` 里调用之后，`ensures` 里字段切片长度的后置状态接不上 | 五子棋通道的每个函数（`sec_setup`、`sec_pair`、`seal`、`unseal`、`on_packet`、`take_packet`、`put_pub_hex`、`sec_code`，界面的 `send_sealed`、`net_step`、`send_stone`）都写 `requires`/`ensures(sec.keys.len >= KEYS_LEN)`，测试和 `carry` 里的调用放回 `if` |
| [#50](https://github.com/weiyangzen/raisin/issues/50) | 守卫学到的下界不进差分图，`wire.len >= len` 加 `if len == 0 { return }` 之后 `wire[0]` 证不出 | 守卫顺序随便写；`common/https.rsn` 的 `byte_at` 删掉，16 处全是直接下标 |
| [#51](https://github.com/weiyangzen/raisin/issues/51) | `>>`、`<<` 的结果只有类型全范围 | `hex_char(k >> 4u64)` 直接写（五子棋的 `put_pub_hex`） |
| [#52](https://github.com/weiyangzen/raisin/issues/52) | 差分图节点上限：16 个四字段结构体绑定之后下一条 `requires` 证不出 | 五子棋的两个报文测试合成一个 strict 的 `test_messages_round_trip`（18 个结构体绑定）；密室逃脱的 `play_cmd` 写全 `requires`，`NO_LINE` 删掉 |
| [#53](https://github.com/weiyangzen/raisin/issues/53) | `if at == s.len { return; }` 之后 `s[at]` 证不出 | `==`、`!=`（配 `at <= s.len`）都能用了；`>=` 照样对 |
| [#54](https://github.com/weiyangzen/raisin/issues/54) | `stdlib::json` 只有 `json_scan` 数 token | `common/jsondoc.rsn` 改成 `stdlib::json` 的一层薄壳：读用 `json_value_end`、`json_member`、`json_array_elem`、`json_number`、`json_string_copy`，写用 `json_put_u64`、`json_put_string`、`json_copy_members_except`；手写的扫描、数字、转义和成员复制全删了（895 行 → 560 行）。壳存在的原因是标准库的这些函数都是 `@verify(checked)`、没有契约，strict 模式的调用方拿到的位置没有范围。副作用：进度文件改成标准库的写法（冒号和逗号两边没有空格），带转义的字符串现在能读出来 |
| [#55](https://github.com/weiyangzen/raisin/issues/55) | `tls13_client_build_hello` 的 ALPN 写死 h2 | `common/https.rsn` 的 `client_build_hello` 就是 `tls13_client_build_hello`（默认 ALPN 只有 http/1.1；要别的用 `tls13_client_build_hello_ex`），手拼的 ClientHello 和写死的私钥偏移 `112` 删了（标准库给了 `TLS13_OFF_*` 常量和 `tls13_client_set_x25519_priv`） |
| [#56](https://github.com/weiyangzen/raisin/issues/56) | `requires` 的顺序决定能不能证 | 顺序不再有讲究；`buf.len >= len` 仍在第一条，只是习惯 |

### v0.12（`a1d188b`，随 v1.0-sci `46ab46c` 一起同步）

2026-12-30 同步。维护者以 #39 的提交关闭了它；原始复现在 v1.0-sci 上通过（`const T: Slice<f32> = [0.0f32, 0.5f32, 1.0f32];` 能编译，`raisin test` 读得到值）。

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#39](https://github.com/weiyangzen/raisin/issues/39) | `const` 切片只能是字符串：`const T: Slice<f32> = [0.0f32, 0.5f32];` 是 `E_PARSE_EXPR` | `const` 切片可以是 `f32`/`f64`/`u64`/`i64`/`u32`/`i32`/`u8`/`bool` 的列表，放进 64 字节对齐的 `.rodata`，`.len` 是静态证明的。打砖块的方向表改回 `const DIR_SIN: Slice<f32> = [...]`、`DIR_COS`，`dir_sin`/`dir_cos` 只剩一行下标 |

### v0.11（`cd4c440`）

2026-12-29 同步。维护者关了 #23、#26、#27、#28、#29；我们开的 #30–#38、#40–#45、#47、#48 在 v0.11 上逐个重跑原始复现全部通过，每条都补了“必须仍然拒绝”的反例（仍被拒）并评论上游，维护者随后全部关闭。#46 也被以 completed 关闭，但它在 v0.11 上仍然复现（见上面「仍开放」的 #52）。#35 的三件事（溢出错误指到表达式、不再把 `Interval::TOP` 当数字打、`E_PRECONDITION_UNPROVEN` 说出是哪条 `requires`）全修了；#37 的 `v8f32` 比较在 `--cpu avx2` 和 `avx512` 下都能构建、原生跑对；#47 的 `digits(200)` 在默认 O3 下原生输出 `three`（v0.10 是 `wrong`）。游戏已改回正式 API：

| Issue | 当初的现象 | 现在的写法 |
| --- | --- | --- |
| [#23](https://github.com/weiyangzen/raisin/issues/23) | `ensures` 不能提及 `inout` 参数；`inout` 调用之后调用方忘掉结构体的全部字段事实 | `go_dir`、`go_phrase` 带 `requires(g.room < ROOMS) ensures(g.room < ROOMS)`，密室逃脱的主逻辑直接用 `g.room`，不再拷贝一份。五子棋的 `try_*` 自守卫入口保留：屏幕的光标和历史值本来就不是证明器能界定的 |
| [#26](https://github.com/weiyangzen/raisin/issues/26) | 同一个乘积只记第一条下界 | 多块同形网格各写 `requires(o.len >= w * h)`；五子棋的 `hx.len == b.len` 是设计如此，不是绕法 |
| [#27](https://github.com/weiyangzen/raisin/issues/27) | 整数转换丢失范围，同一个值转两次互不相干 | 直接转换即可；数独里 `let vu = v as u64` 只绑一次是写法清楚，不是绕法 |
| [#28](https://github.com/weiyangzen/raisin/issues/28) | 带载荷的枚举不能和单元变体比 | 扫雷的测试改回 `action_for(term::KEY_DROP) != Action::Reveal` |
| [#29](https://github.com/weiyangzen/raisin/issues/29) | 偏移下标证不出，同偏移子切片丢长度关系 | 打砖块的 `hit_brick` 接整块切片加偏移 `i`，契约 `requires(x0.len >= i + 8u64)`，`x0[i + b]` 直接可证 |
| [#30](https://github.com/weiyangzen/raisin/issues/30) | 标志控制的循环里守卫下修改的计数器被放宽 | 猜单词 `render` 仍把 `rows` 夹到 `TRIES`：那是渲染逻辑，不再是为证明器 |
| [#31](https://github.com/weiyangzen/raisin/issues/31) | 同一个常量乘积算两次没有可证长度 | `HISTORY_LEN` 这类 `const` 保留，写法清楚 |
| [#32](https://github.com/weiyangzen/raisin/issues/32) | 循环里 `&&` 的短路块被当成回边做 widening | 数独 `search` 去掉了那句永远为假的 `if size > MAX_SIZE { return 0u64; }`，`left = left - 1u64` 不再写 `-%` |
| [#33](https://github.com/weiyangzen/raisin/issues/33) | 乘积带切片长度上界时区间被换成 `[0, 2^48]` | 数独 `dig` 的 `cells - 1u64` |
| [#34](https://github.com/weiyangzen/raisin/issues/34) | `!= 0u64` 的守卫不变成 `> 0u64`，等值守卫不给下界 | 猜单词 `daily_word` 的 `count == 0u64`；数独的 `cu != 0u64`、`limit == 0u64` |
| [#35](https://github.com/weiyangzen/raisin/issues/35) | 诊断指错位置、不说哪条 `requires` | 不用再逐个注掉定位 |
| [#36](https://github.com/weiyangzen/raisin/issues/36) | 浮点转整数没有区间 | `cell_of` 保留：它把上界写成了契约，比在每处守卫清楚 |
| [#37](https://github.com/weiyangzen/raisin/issues/37) | 向量比较没有后端 | 打砖块仍用深度算法（要的是每条 lane 的深度，不是掩码） |
| [#38](https://github.com/weiyangzen/raisin/issues/38) | `stdlib::math` 没有 f32 的 `sqrt`、`floor`、三角函数 | 有了 `sqrt_f32`、`floor_f32`、`ceil_f32`、`abs_f32`、`sin_f32`、`cos_f32`、`atan2_f32`。打砖块的方向表后来改成了 `const` 切片（#39 在 v0.12 修了） |
| [#40](https://github.com/weiyangzen/raisin/issues/40) | 计数循环结束后关于计数器什么都不知道 | 密室逃脱 `build_names`、`split_words` 去掉了循环后的守卫和末尾夹取，`i - from` 不再写 `-%`，`ensures(result <= MAX_WORDS)` 直接证得出 |
| [#41](https://github.com/weiyangzen/raisin/issues/41) | 契约形状被拒 | 两个变量相加比常量、变量乘字面量比切片长度、`i < w * h`、`ensures` 里的 `||` 都能用。带变量的回绕运算仍然不能写（故意拒绝，信息说清楚了） |
| [#42](https://github.com/weiyangzen/raisin/issues/42) | 返回结构体的函数写不了 `ensures(result.<field>.len ...)` | 密室逃脱的 `make_table` 从 arena 里建出 `Names`，带四条 `ensures(result.<field>.len >= cap)`，`main` 和两个测试都改用它；原来的 `make_tables`（15 个 `inout` 参数）删了 |
| [#43](https://github.com/weiyangzen/raisin/issues/43) | 契约里的常量表达式溢出不报错 | 现在是 `E_LIT_OVERFLOW`，指在契约上 |
| [#44](https://github.com/weiyangzen/raisin/issues/44) | 函数返回的切片在 `@verify(checked)` 里也按可能别名处理 | 真别名仍被拒（`put(buf, pos, buf[0..4])` 是 `E_ALIAS_DUPLICATE_INOUT`）。写缓冲区的函数按值传 `buf: MutSlice<u8>` 的写法保留，`ensures(result <= buf.len)` 认它 |
| [#45](https://github.com/weiyangzen/raisin/issues/45) | `hashmap` 没有字节串哈希，`hm_get_or` 分不清“没有” | `hashmap::fnv1a_bytes(text)`（密室逃脱的 `build_names`、`find_entry`），手写的 `hash_text` 删了；`hm_get(hm, key, out) -> bool` 也有了 |
| [#47](https://github.com/weiyangzen/raisin/issues/47) | O3 丢掉 `while` 循环里 `u64` 除以常量的魔术常数 | 不用再回避这种循环 |
| [#48](https://github.com/weiyangzen/raisin/issues/48) | 循环体里 `if` 套 `if` 之后的条件赋值失去范围 | 不用再回避；五子棋 `best_move` 的 `comes_after`、`beats`、`look` 保留，循环扁平更好读 |

v0.11 还带来 `stdlib::math` 的一批函数（见 #38）、`hashmap::fnv1a_bytes` 和 `hm_get`（见 #45），以及运行时 CPUID 分派；所有游戏在 Linux x86-64 冒烟里照常跑通（含加密联机五子棋和 JSON 进度文件）。做加密联机五子棋时在 v0.11 上又撞出 #49（新的 `inout` 契约功能）、#50 和 #51（后两条 v0.10 就有），做 JSON 进度文件时撞出 #53、#54，都带最小复现提了上游。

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

没有。记在本页的问题默认都提到上游（2026-12-28 起）；复查扫雷、推箱子时留在这一节的四条已并入 #41 和 #43。「仍开放」末尾那条“说不出字段没变”是有意不提的，理由写在那里。

## 用这些 API 时注意

- `os::stdin_raw` 只关了 ICANON 和 ECHO，ISIG 还开着。Ctrl-C 杀掉游戏后终端仍是 raw，所以 `scripts/play.sh` 保留恢复终端的 trap。
- stdin 不是终端时 `os::stdin_raw(true)` 返回 `-25`（ENOTTY）。游戏要检查返回值并退出；否则 `os::stdin_read_timeout` 会立即返回 0，主循环空转。
- `os::read_file` 装不下时截到缓冲区大小，返回值正好等于 `buf.len` 时分不清“正好装满”和“被截断”。猜单词把它当过长处理，退出码 2。
- 方向键是 `ESC [ X` 三个字节。`read_press` 每次只取一个字节，读到 ESC 后会再等一小会儿（`ESC_WAIT_MS`）：连发的按键逐个解码，单独的 ESC 才是一个键。
- strict 模式里，一个按值传进来的 `Slice` 参数再转给旁边的 `inout` 参数的函数时要 `disjoint_check(blob, start);`（密室逃脱的 `make_table`），直接写字面量或刚分配的切片则不用；`@verify(checked)` 里不再报这个（#44 修了）。`disjoint_check` 只认写的那一对。
- `raisin build` 现在要求入口模块有 `main`。只有 `@test` 的模块用 `raisin test` 跑；要原生产物就加 `--emit obj`。
- 契约检查器只认几种形状，其余都报 `E_CONTRACT_UNSUPPORTED`。v0.11 能写的：切片长度和变量、变量加减字面量、变量乘字面量比（`t.len >= a + 5u64`、`t.len >= w * 2u64`）；两个变量相等或比大小；纯常量表达式（溢出是 `E_LIT_OVERFLOW`，指在契约上）；二维表的形状 `t.len >= w * h` 配 `x < w`、`y < h`，或者 `i < w * h`；`&&`、`||`；`ensures` 里的 `||`；返回结构体的字段（`ensures(result.start.len >= cap)`）；`inout` 参数和 `inout` 结构体字段的后置状态（`ensures(g.room < ROOMS)`）。仍然不能写的：带变量的回绕运算（`+%`、`-%`、`*%`，故意拒绝）、契约里调用函数、`old(...)`。`requires(t.len >= a + 5u64)` 现在能证 `t[a + 4u64]`，`requires(x0.len >= i + 8u64)` 能证 `x0[i + b]`（`b < 8`）。
- `@verify(checked)` 的函数也要在调用处证明被调方的 `requires`。用精确的等值判断最省事，比如 `if typed_len != WORD_LEN { ... } else { typed[0..typed_len] }`；证不了的就让被调方自己夹住。
- 按值传的 `MutSlice` 参数（不带 `inout`）再转交给别的函数的 `inout` 参数时，和旁边的 `Slice` 参数算可能别名，报 `E_ALIAS_EXTERN_UNCHECKED`。把这些参数也声明成 `inout` 就不用 `disjoint_check`。
- 契约里不能调用函数：`requires(least <= givens_target(9u64, level))` 是 `E_CONTRACT_UNSUPPORTED`，哪怕是 strict 模式下能证的纯函数。
- RefEval 对每个测试有步数上限，超了报 `step limit exceeded in RefEval`，要 21 秒左右。数独只测 16x16 的简单档就是这个原因，9x9 困难题一个测试里也只能放三道；原生代码上同一件事是几毫秒。
- `raisin check` 一个文件时，有一处类型错误（比如 `E_RET_TYPE_MISMATCH`）就整个文件不跑证明，其它函数看起来像是通过了。探针文件里要先清掉类型错误再看证明结果。
- `raisin test` 的原生测试只在 Linux x86-64 上跑（macOS 上 `NativeTest=0`），而且只对编译矩阵里的 CPU 跑：一个 `@test` 可达的函数里有该 CPU 不认的 SIMD 宽度，这个测试就在这个 CPU 上跳过；v1.4 起汇总行有 `Skipped=`，每个跳过有一行 `SKIP:`（#62 之前是按整个模块连导入一起算，而且不提示）。想在容器里跑原生差分用 `scripts/linux-native-test.sh`：交叉编译一份 Linux 的编译器，再对全部游戏跑 `raisin test --cpu auto`，Rosetta 容器里是 scalar 和 avx2 两个目标（做法见 [SETUP.md](SETUP.md)）。
- 没写 `@verify(checked)` 的函数，`raisin check` 和 `raisin test` 都按 strict 模式证明，下标和溢出要全证出来；只想看运行结果的探针函数标上 `@verify(checked)`，不然先被证明错误挡住（2026-12-29 做 HTTPS 词表时确认）。
- 字符串字面量的 `\x` 转义正好取两位十六进制，`"\x00\x10\x00\x0b\x00\x09\x08http/1.1"` 是 15 字节；手数字节数错了只会表现为“找不到”，用 Python 生成或核对字面量。
- 用 `simd::*` 的程序要 `--cpu avx2` 构建（打砖块）；`raisin test` 会把它交叉编译到 Avx2 和 Avx512 两个目标，两个都得过。
- SIMD 循环的证明靠 `requires(a.len >= n_vec + 8u64)` 配 `for i in 0..n_vec step 8`：证明器只知道 `i < n_vec`，所以切片要比实际用的多 8 个元素（砖 48 块分配 56，粒子 256 个分配 264）。
- 向量里取一个标量没有指令，只能 `simd::store` 到切片再读；`simd::select` 只有 AVX-512 目标有，`simd::ieee_min`/`ieee_max` 后端没有降级。
- `fma` 和 `a * b + c` 的舍入不同：拿 SIMD 核和标量算式对比的测试要用容差（打砖块的粒子测试）。
- 标量浮点在 strict 模式下没有额外要求：`+ - * /`、取负、比较、`u64 as f32`、`f32 as u64`、`f32 as f64`、结构体里的 `f32` 字段、`inout` 结构体参数都能直接写；`x as u64` 之后 `if cx < n` 也算数了（#36 修了）。
- `ensures` 现在能写 `inout` 参数和 `inout` 结构体字段的后置状态（`ensures(x > 0u64)`、`ensures(g.room < ROOMS)`），调用方在调用之后就知道这些。说不出“这个字段没变”，不碰某个字段的函数要么加一句 `requires(f > 0u64) ensures(f > 0u64)`，要么调用方自己再设一次。按值传 `buf: MutSlice<u8>` 的写法照样能用，`ensures(result <= buf.len)` 也认。

- `arena mem(N)` 里分配超过 N 时，进程直接以 Illegal instruction 结束（`ud2`），没有任何提示。每次分配都向上对齐到 64 字节，所以 N 要按每项多算 63 字节。扫雷的 arena 原来是 65536，装不下 40x30 的最大盘面（候选格数组改成 u64 后连 33x24 都装不下）：一点开始就 Illegal instruction。现在是 `ARENA_BYTES` = 131072，预算写在常量旁边，smoke 里跑一遍 40x30。探针里给大缓冲区时也要把 arena 开大。
- `stdlib::random`：`@verify(strict)`；v1.5 起 `integers_u64` 带 `ensures((hi <= lo && result == lo) || (result >= lo && result < hi))`，`uniform01` 带 `ensures(result >= 0.0 && result < 1.0)`（#57），`shuffle_u64` 没有 `requires`，内部把 `n` 夹到 `arr.len`，所以 `n > arr.len` 时只洗前 `arr.len` 个、不报错。`pcg64_seed(init_hi, init_lo, seq_hi, seq_lo)` 是 O'Neill 的参考构造（`state = 0; step; state += init; step`，`inc = (seq << 1) | 1`），`pcg64_next_u64(rng)` 是 xsl-rr；`integers_u64(rng, lo, hi)` 是 `[lo, hi)` 上的 Lemire 拒绝采样，`hi <= lo` 时回 `lo`；`uniform01(rng)` 是 `[0, 1)` 的 `f64`；`shuffle_u64(rng, arr, n)` 是完整 Fisher-Yates（`n - 1` 次采样）；`splitmix64_seed(seed)`、`splitmix64_next(rng)`，从 0 播种的前两个输出是 `0xE220A8397B1DCDAF`、`0x6E789E6AA1B965F4`。生成器是普通结构体：`let mut` 持有、`inout` 传参、从函数返回都行。`multivariate_normal` 不再经过 `linalg_factor`（#62），所以导入 `stdlib::random` 不会把 BLAS 的 64 字节向量带进模块。参考值用按规范独立写的 Python 算（`common/rng.rsn`、扫雷和五子棋的测试）。
- UDP：`os::udp_bind(ip, port, sockbuf, reuseport)` 返回 fd 或 `-errno`（`-98` 是端口被占；端口给 0 由系统挑，`os::udp_local_port` 读回来）。`os::udp_recvfrom` 没有数据报时返回 `-11`（EAGAIN），数据报比缓冲区长就截断。`os::udp_poll(fd, timeout_us)` 返回 1 可读、0 超时、负数 errno。往没人监听的端口 `udp_sendto` 不报错，之后也不会收到 ECONNREFUSED（没 connect 的套接字），所以“对方不在”只能靠超时判定。`net::peer_pack(ip, port)` 就是 `ip << 32 | port`。
- `os::realtime_sec()` 是墙上的钟，秒，`effect(io)`，RefEval 里测不到：把"今天是第几天"这种纯计算单独写成函数去测，取钟的那一句留在界面里（猜单词的每日挑战）。
- `crypto_sha256::hmac_sha256(key, key_off, key_len, msg, msg_off, msg_len, out32, out_off)` 是 `@verify(checked)`、没有 `requires`，`out32` 按值传，要留够 `out_off + 32` 字节；结果和 Python 的 `hmac.new(key, msg, hashlib.sha256)` 一致。密钥是函数返回的切片时（那天的词），先接住再对每个 `inout` 缓冲区 `disjoint_check`（strict 模式的规矩）。
- `crypto_x25519::x25519(scalar, scalar_off, u_coord, u_off, out32, out_off)`、`x25519_public(scalar, off, out32, out_off)`，`crypto_chacha::chacha20_poly1305_seal(key, key_off, nonce, nonce_off, aad, aad_off, aad_len, pt, pt_off, pt_len, ct_out, ct_off, tag_out, tag_off)` 和 `chacha20_poly1305_open(..., ct, ct_off, ct_len, tag, tag_off, pt_out, pt_off) -> bool`，`crypto_sha256::hkdf_extract(salt, salt_off, salt_len, ikm, ikm_off, ikm_len, out_prk, out_off)`、`hkdf_expand(prk, prk_off, info, info_off, info_len, out, out_off, out_len)`：都是整块切片加偏移、没有 `requires`，`off + 长度` 要自己留够；把 `inout` 结构体的切片字段按值传进去（`seal(sec.keys, K_SEND, ...)`）不用 `disjoint_check`。结果和 Python 按 RFC 7748/8439/5869 算的逐字节一致（五子棋的 `test_the_encrypted_channel`）。`os::getrandom(dst, len) -> i64` 返回取到的字节数，要和 `len` 比。
- 按偏移写缓冲区：`requires(at + 2u64 <= buf.len)` 现在能证 `buf[at + 1u64]`（#29 修了）；写成 `requires(at +% 2u64 <= buf.len)` 仍是 `E_CONTRACT_UNSUPPORTED`（契约里不能有回绕运算，故意的）。
- TCP：`os::tcp_connect(ip, port, "", 0, 0)` 的 `ip` 是 4 或 16 字节的二进制，不是文本；套接字是非阻塞的，连接还在进行（EINPROGRESS）也返回 fd，要等 `epoll_wait` 说可写再 `os::tcp_get_error(fd)`（SO_ERROR，正数 errno，0 才是连上了）。没人监听时回环地址上直接 `-111`。`os::tcp_read` 没数据时返回 `-11`（EAGAIN），对方关了返回 0；`os::tcp_write` 可能只写一部分，缓冲区满时 `-11`。`os::epoll_ctl` 的 MOD 每次等之前改一次兴趣集（IN 和 OUT 一起注册的话非阻塞套接字几乎总是可写，等读就会空转）。`os::tcp_accept` 的 peer 缓冲区要 20 字节。`os::tcp_listen(ip, 0, ...)` 让系统挑端口，`os::tcp_local_port` 读回来。RefEval 有一套虚拟 TCP（`tcp_listeners`/`tcp_conns`）：`tcp_connect` 立刻建好两条连接并把服务器那头排进监听队列，读写都是同步的，`epoll_wait` 没事件时把虚拟时钟拨快超时那么长，所以单线程的测试能在客户端的两个阶段之间演服务器（`common/https.rsn` 的 TCP 测试）；`os::fork` 在 RefEval 里是假的，没有子进程。
- `crypto_tls13`：全是 `@verify(checked)`、没有 `requires`，返回值也没有范围（`tls13_client_build_hello` 的长度、`tls13_open_record` 的明文长度都要自己守卫再用）。ClientHello 用 `tls13_client_build_hello(st, sni, rand96, out, off)`，ALPN 默认只有 http/1.1（v1.0.1 起，#55），要别的用 `tls13_client_build_hello_ex(st, sni, alpn, rand96, out, off)`（`alpn` 是 RFC 7301 的线上格式）或 `tls13_client_build_hello_suite`（再选密码套件）；`TLS13_OFF_*` 状态偏移是公开常量，`tls13_client_set_x25519_priv`、`tls13_client_set_session_id` 代替写死偏移。`tls13_client_process_encrypted_flight(st, hs, hs_len, ...)` 要一次拿到整个 flight（EE + Certificate + CertificateVerify + Finished），Finished 后面还有字节是 `-35`，所以客户端要按握手消息头自己判断 flight 收全了再调。`tls13_open_record` 要外面那条记录的 payload 长度（不含 5 字节头），17 到 16640。`x509_extract_p256_pubkey` 认的是 `OID_P256` 紧跟 `03 42 00 04` 的 SPKI（OpenSSL 的 P-256 证书就是这样）。和 OpenSSL 3.3 的 `s_server -tls1_3 -alpn http/1.1` 握手、`-WWW` 取文件都对（`scripts/linux-smoke.sh`）。
- `stdlib::json`（v1.0.1 起，#54）：读的是 `json_value_end(doc, pos, end)`（严格按 RFC 8259 校验，深度最多 64，找不到回 `JSON_NOT_FOUND`）、`json_member(doc, obj_start, obj_end, key) -> JsonSpan{start, end, found}`、`json_array_elem(doc, arr_start, arr_end, idx)`、`json_find(doc, "a.b.0")`、`json_number(doc, start, end) -> JsonNumResult{val_i64, val_u64, is_neg, ok}`（认负数，不认前导零）、`json_array_numbers`（写 `i64`）、`json_string_copy`（解转义，含 `\uXXXX`）、`json_string_eq`；写的是 `json_put_u64`、`json_put_i64`、`json_put_string`（转义引号、反斜杠和控制字符）、`json_copy_members_except(doc, obj_start, obj_end, key, out, off, lead)`（写成 `"key":value`，逗号分隔，不带空格；按成员检查容量）。全是 `@verify(checked)`、没有契约，strict 模式的调用方要自己夹结果，所以 `common/jsondoc.rsn` 还在，只是一层带契约的壳。
- `stdlib::http1`（v1.3 起）：`http1_parse_response_head(buf, len, out_meta)`（状态码、正文偏移、Content-Length、chunked/close 标志）、`http1_decode_chunked`、`http1_sse_next_data`，`http1_format_request_headers` 固定写 `Accept: text/event-stream` 和 `Connection: keep-alive`，是给 SSE 客户端用的。游戏还没用上（`common/https.rsn` 自己读响应头，chunked 的回答拒绝）。`stdlib::dns` 同一版加的，也没用上。
- 线程（v0.13 起，编译器内建，标准库里没有对应的 `.rsn`）：`os::thread_spawn_raw(stack: MutSlice<u8>, tid_slot: MutSlice<u32>) -> i64` 发 `clone`（标志 `0x00210F00`：VM|FS|FILES|SIGHAND|THREAD|CHILD_CLEARTID），父线程得到 tid，子线程得到 0 并在同一个函数里从下一句继续。v1.4 起（#60、#61 修了）子线程拿到的是发起 spawn 那个函数栈帧的私有拷贝，放在栈切片的顶端（`child_rsp = ((ptr + len) & !15) - 16 - frame_size`），局部的溢出各写各的，栈切片之外一个字节都不碰；父子共享的只有 arena 和堆。栈切片至少 `max(frame_size + 2048, 4096)` 字节。内核在子线程退出时把 `tid_slot[0]` 清零，所以 join 的写法是起线程前把它置 1，之后 `os::futex_wait(tid, 0u64, 1u32, 10u64)` 等它变 0。`os::thread_exit(code: i32)` 只结束调用它的线程。`os::futex_wait(buf, idx, expected, timeout_ms) -> i64`、`os::futex_wake(buf, idx, max_wake)`。`atomic::load_u32/load_u64(buf, idx)`、`store_u32/store_u64(buf, idx, val)`、`fetch_add_*`、`cas_*`、`atomic::fence()`：strict 模式下做边界检查，`job[4]` 这种下标要 `requires(job.len >= 5u64)`。RefEval 不真的起线程：`thread_spawn_raw` 返回一个假的 tid，子线程那条分支不会跑，`futex_wait` 不阻塞，所以走线程的路只能在 Linux x86-64 上验（五子棋人机模式，smoke 里两段）。
- `arena` 不是类型：不能把 `arena` 传给帮手函数，分配只能在用它的那个 `arena` 块里写。从 arena 数据算出来的结构体不能 `return` 出 `arena` 块（`E_ARENA_ESCAPE`），哪怕是取一个 `u64` 字段——在块里比较完再返回常量。
- **原生代码不对而 RefEval 对时，先用 `--opt O2` 再编一遍**，再和默认的 O3 比。反汇编用 `raisin build x.rsn -o x.o --emit obj` 加 `xcrun llvm-objdump -d -M intel --no-show-raw-insn -r x.o`。

## 语言上要注意的写法

这些是语言本身的规矩，没有提 issue，但报错信息不太直白：

- `by` 是关键字，不能当变量名。
- 函数调用的结果不能直接取字段：`parse(buf, n).kind` 是 `E_FIELD_ACCESS`，要先 `let m: Msg = parse(buf, n);`。
- `import` 的路径只能是相对的（`./gomoku_core as core`、`../common/term as term`），写绝对路径是解析错误。放在别处的探针要复制到被导入模块的旁边。
- 关联函数要写成 `RingBuf::<u64>::new(...)`；`RingBuf<u64>::new(...)` 是语法错误。
- 泛型只接受基础类型（`E_GENERIC_CONSTRAINT`）：没有 `Option<枚举>`、`ArenaBuf<结构体>`。"可能是某个枚举"的返回值改用 `inout` 参数加 `bool` 返回值。
- `str::str_fmt_u64` 要求 `dst.len >= 24`，每个调用方都要在自己的 `requires` 里重述，否则 `E_PRECONDITION_UNPROVEN`。
- 被调方的 `requires` 在调用处一律检查，调用方是 `@verify(checked)` 也不例外。
- `RingBuf::push` 带 `@must_use`，返回值要接住，或者写 `let _ = ...`。
- 带载荷的枚举可以和单元变体比（`x != Action::Quit`，v0.11 起）；两个带载荷的值之间不能比（`E_BINOP_INVALID_TYPE`），用 `match`。
- 会改的绑定必须写 `let mut`（`E_IMMUT_ASSIGN`）。
- `if` 不能当表达式：`let x = if c { a } else { b };` 是 `E_PARSE_EXPR`，要写成带 `return` 的函数。
- `const` 切片可以是数字列表（v0.12 起，#39 修了）：`const T: Slice<f32> = [-0.5f32, 0f32, 1f32];`，元素类型要一致（`[1u64, 2u64]` 标成 `Slice<f64>` 是 `E_TYPE_MISMATCH`），函数体里也能写 `let s: Slice<f32> = [1.0f32, 2.0f32];`。
- 字符串字面量不能靠相邻拼接（解析错误），`const` 切片也不能用 `+` 拼起来。字面量里可以直接写真实换行：猜单词的多行词表就是一个跨行的 `Slice<u8>` 字面量。
- 等值守卫会代进契约：`if size == 4u64 { f(g, size); }` 能证出 `f` 的 `requires(g.len >= size * size)`，`if size > 16u64 { return; }` 之后 `size` 的区间是 `[..., 16]`，嵌套在 `||` 里也行（2026-12-27 做数独时确认）。
- 哨兵值和范围要分开两个变量。`if x != NONE && x > MAX { return; }` 之后 `if x != NONE { f(x); }` 证不出 `f` 的 `requires(x <= MAX)`：两条落空的路径各是 `[NONE, NONE]` 和 `[0, MAX]`，合并成没有区间；把守卫挪进函数（`if !ok(x) { return; }`）一样证不出，返回的 `bool` 不会带回参数的范围。写成 `flag: bool` 加范围里的数字（猜单词每日挑战的 `daily`/`daily_day`，普通局的 `daily_day` 是 0）就没事（2026-12-28 确认）。
- 守卫里的和式在 v0.11 上能直接用：`if at + i >= end { break; }` 之后 `doc[at + i]` 可证（v0.10 上不行，要先把 `at + i` 放进局部变量）。但和式本身不能溢出：`at + i` 要有 `at + K <= buf.len` 配 `i < K` 这类契约，否则 `E_ARITH_OVERFLOW`；循环变量加常数用 `+%` 或先有 `i < len`。
- 循环里从调用结果给计数器赋值（`i = string_end(doc, len, i)`），循环之后就不知道 `i >= at` 了：`ensures(result >= at)` 证不出，别写。只要 `result <= len`。
- `ensures(result <= len || result == NONE)` 语法上接受，调用方用不上（`if e == NONE { return }` 之后 `e <= len` 仍不知道）。"没找到"用范围内的值表示：位置回原样（`result == at`），`document` 回 `len`，数字用 `NONE`（数字 0 是合法值）。
- `ensures(result + at <= limit)` 这类复合后置条件证不出（`k - at` 之后 `(k - at) + at` 和 `k` 对证明器不是一回事）；写 `ensures(result <= limit)`，调用处再守卫。
- 函数参数不能重新赋值（`E_IMMUT_ASSIGN`）：要夹的时候复制到 `let mut` 局部变量。
- `@verify(checked)` 里把外部切片（词表 `list`）和 `inout` 参数一起传给函数，也要先对每个 `inout` 参数 `disjoint_check(list, x)`，否则 `E_ALIAS_EXTERN_UNCHECKED`。
- 测试里的 `arena mem(N)` 要装得下所有分配：超了是 `arena capacity exceeded` 的 trap，不是编译错误。
- 运行时尺寸的二维表：`requires(t.len >= w * h) requires(x < w) requires(y < h)` 能证 `t[y * w + x]` 和 `for i in 0..(w * h)`，`w` 和 `h` 是同一个变量也行；同一个乘积可以出现在多个切片的契约里（`requires(o.len >= w * h)`，v0.11 起）。从切片里读出来的值当下标要带运行时守卫，比如 `if p >= cells { continue; }`。
- 守卫的顺序、`>>`/`<<` 的区间、`inout` 结构体在 `if` 里调用、`if at == s.len { return; }`、`requires` 的顺序、常数下标：v1.0.1 都修了（#49–#53、#56），不用再绕。
- 范围契约两种写法都行：一对位置 `requires(from <= to) requires(to <= buf.len)`，或者起点加长度 `requires(off + len <= buf.len)`（v1.5 起 #59 修了：`i < len` 下的 `buf[off + i]`、调用处 `if n > buf.len { return; }` 之后的 `f(buf, 0u64, n)` 都证得出；`buf[off + len]`、`i <= len` 的循环、没有守卫的调用处仍拒）。`requires(len <= buf.len - off)` 仍是 `E_CONTRACT_UNSUPPORTED`。`common/https.rsn` 用的是 `(from, to)`，不必改。
- 循环条件写纯比较，访问之前守卫：`while i < len { if i + 4u64 > len { break; } buf[i + 3u64] }` 能证，`if len - i < 4u64 { break; }` 证不出 `i + 3 < len`（差式守卫不进和式，v1.0.1 上仍然如此）。`while i + 2u64 <= limit` 还会先报溢出（v1.0.1 上也是）。
- 循环带出来的变量循环之后要夹一下再用：`if found < at || found > limit { return limit; }`。循环里 `return i + 2u64` 会丢掉 `ensures(result >= at)`，改成 `found = i + 2u64; break;` 再夹。
- 契约里能写浮点比较了（v1.5 起，#58 修了）：`ensures(result >= 0.0f32 && result < 1.0f32)`、`requires(x >= 0.0f32)` 都认，证明器有四态的 `FpInterval`。规矩是 IEEE 的有序比较：`if !(x >= 0.0f32) { return ...; }` 之后才有 `x >= 0.0f32`，`if x < 0.0f32 { return ...; }` 之后没有（NaN 两边都假，这样写报 `E_POSTCONDITION_UNPROVEN`）。`f64` 转 `f32` 不会把上界带过来（刚小于 1 的数会变成 1.0f32），窄化之后要再守一道。
- 标准库函数有契约的就用契约：`dice::below` 直接 `return random::integers_u64(rng, 0u64, n);`，`dice::unit` 直接写 `ensures`；其它没有契约的标准库函数（`crypto_*`、`tls13_*`、`json_*`、`http1_*`）在 strict 模式下拿到的结果仍要自己夹。
- 字面量的字节数别手数：`"\x00\x10\x00\x0b\x00\x09\x08http/1.1"` 是 15 不是 14，`mem::copy` 少拷一个字节，后面全部错位，测试只看到一个"找不到"。用 Python 生成字面量或者数一遍。

## 提 issue 时写清

- 最小 `.rsn` 复现和实际命令
- 期望行为与实际行为
- 编译器源码里的可疑位置（若已定位）
- 这款游戏为什么需要该能力
- 带数字的结论写明机器：Docker 的 x86-64 容器在 Apple Silicon 上是 Rosetta 转译（`VirtualApple`，有 AVX2、没有 AVX-512），不是真机；#62 先写成“有 AVX2 的 CPU”、后来才补的说明

## fork 临时补丁

目前没有。若为了让游戏继续而改了 `0xenzyme/raisin`，在这里补一行：补丁摘要、对应 issue、如何撤回。
