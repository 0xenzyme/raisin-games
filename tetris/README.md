# Raisin Tetris

[raisin-games](../) 里的第一个游戏：用 [Raisin](https://github.com/weiyangzen/raisin)（`.rsn`）语言写的终端俄罗斯方块 —— 用来验证 Raisin v0.3 工具链能不能撑起一个小游戏。

- 纯 `.rsn` 实现：游戏逻辑 + ANSI 终端渲染 + 自动演示
- 编译产物是 ~24 KB 的 Linux x86-64 静态 ELF（无 libc，直接 syscall）
- 当前是**自动演示版**：v0.3 的 `os::*` 还没有 stdin 输入 / 时钟 / 终端控制内建，做不了实时键盘交互（见「限制」）

## 文件

| 文件 | 说明 |
| --- | --- |
| `tetris_core.rsn` | 纯游戏逻辑：7 种方块 × 4 旋转（4×4 位掩码）、碰撞、锁定消行、LCG 随机 |
| `tetris.rsn` | 渲染 + 主循环：`/proc/uptime` 节流、自动下落 / 随机横移 / 旋转、计分 |
| `selftest.rsn` | 原生自测：形状掩码、碰撞、消行断言（返回码 0 = 全部通过） |

## 构建 & 运行

需要 Raisin v0.3 编译器（[weiyangzen/raisin](https://github.com/weiyangzen/raisin)）和一台 Linux x86-64 机器跑生成的 ELF（macOS 上 `raisin run --ref` 走 RefEval，stdout 只写内存不打印）。

```bash
git clone https://github.com/weiyangzen/raisin
cd raisin
cargo build --release --manifest-path targets/x86_backend/raisin_x86/Cargo.toml
export RAISIN=$PWD/targets/x86_backend/raisin_x86/target/release/raisin

# 编译（需在 raisin 仓库根目录执行，stdlib:: 靠入口文件向上 / CWD 查找）
$RAISIN build /path/to/raisin-games/tetris/tetris.rsn -o /tmp/tetris --cpu scalar

# 在 Linux x86-64 上运行（-t 交互终端可看 ANSI 动画）
/tmp/tetris [pieces=10] [tick_cs=6]
```

`--cpu scalar` 最通用；也可试 `avx2` / `avx512`。

参数：`pieces` = 自动演示几块（默认 10），`tick_cs` = 每一步间隔的百分之一秒（默认 6，即 60ms）。

运行输出示例（去掉 ANSI 后的最后一帧）：

```text
RAISIN TETRIS  score=20  lines=0  piece=2
+--------------------+
| . . . . . . . . . .|
...
|[][] . . . . . . . .|
|[] . . . . . .[][] .|
|[] . . . . . . .[][]|
+--------------------+
```

## 测试

```bash
# 以下命令都在 raisin 仓库根目录执行（stdlib:: 解析需要）

# RefEval 单元测试（macOS / Linux 均可）
$RAISIN test /path/to/raisin-games/tetris/tetris.rsn

# 原生自测（Linux x86-64）
$RAISIN build /path/to/raisin-games/tetris/selftest.rsn -o /tmp/selftest --cpu scalar
/tmp/selftest; echo exit=$?    # 期望 exit=0
```

## 限制（Raisin v0.3）

- `os::*` 只有 `arg_count/arg_len/arg_copy`、`read_file/write_file`、`stdout_write/stderr_write`、`exit`：没有 stdin 非阻塞/超时读取、没有 monotonic 时钟 / nanosleep、没有 termios/ioctl。本 demo 用 `/proc/uptime` 计时 + busy-wait，所以只能自动演示。
- `inout` 标量参数不会写回（`inout` 只对 struct / slice 生效），本代码用返回值传游标绕开。
- 跨模块 `const` 同名会报 `E_DUP_CONST`（import 后并入同一命名空间）。
- `stdlib::` 依赖从入口文件 / 工作目录向上查找 `stdlib/`，在仓库外编译需要在 raisin 仓库根目录执行。
