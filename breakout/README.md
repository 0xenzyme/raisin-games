# Raisin Breakout

终端打砖块。球在 64×22 的场地里飞，挡板接住它，打掉顶上的砖；砖打完进下一关，球掉下去丢一条命，三条命用完结束。三个关卡轮流出现，每过一关球快一点。

这是仓库里第一款用浮点和 SIMD 的游戏：球的位置、速度是 `f32`，砖块和火花是结构数组（SoA）的 `f32` 切片，碰撞检测和粒子更新都用 `v8f32` 一次算 8 个，分数弹窗放在 Auto-SoA 的 `Table<Popup>` 里由编译器自动向量化。

## 文件

| 文件 | 说明 |
| --- | --- |
| `breakout_core.rsn` | 球的移动与反弹、挡板、砖块的 SIMD 碰撞、火花粒子、分数弹窗、关卡数据；纯逻辑，strict 模式，全部内存访问静态证明 |
| `breakout.rsn` | 渲染、按键、帧循环；`@verify(checked)` |

共享终端读写在 [`../common/term.rsn`](../common/term.rsn)。

## 构建

在仓库根目录执行：

```bash
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test breakout
$RAISIN build breakout/breakout.rsn -o /tmp/breakout --cpu avx2
```

**必须用 `--cpu avx2`**：`simd::*` 指令只有 AVX2 和 AVX-512 目标会降级，`--cpu scalar` 直接报 `F17: SimdBroadcast unsupported on Scalar target`。生成的 Linux x86-64 ELF 需要 AVX2 的 CPU；Apple Silicon 上 Docker 的 x86-64 容器（Rosetta）可以跑，AVX-512 的产物则不行。

## 运行

```bash
scripts/play.sh /tmp/breakout              # 玩，从第 1 关开始
scripts/play.sh /tmp/breakout play 2       # 从第 2 关开始
scripts/play.sh /tmp/breakout demo         # 自己玩：挡板跟着球，600 帧后退出
scripts/play.sh /tmp/breakout demo 3 2000  # 第 3 关，2000 帧
/tmp/breakout sim 1 600                    # 不要终端：跑一遍，打印结果，正常退出码 0
```

| 按键 | 作用 |
| --- | --- |
| 方向键或 A、D | 移动挡板，一次 2 格；按住会连发 |
| 空格或 Enter | 发球。球停在挡板上时才有效 |
| P | 暂停。再按 P 继续 |
| R | 重开本关 |
| N | 跳到下一关 |
| Q 或 Esc | 退出 |

发球的方向由球落在挡板上的位置决定：打在中间直着往上，越靠边越斜，最边上是 72°。砖上标的字符是它还要挨几下：`+` 一下，`%` 两下，`#` 三下，`@` 是钢板，打不烂也不算数。打碎一块砖得它血量 ×10 分，并溅出一把火花。

`demo` 和 `sim` 是同一套逻辑：挡板每帧最多追 6 格去对准球，球一停就发。`sim` 不碰终端、不休眠，种子固定，所以同一条命令永远给出同一行：

```
breakout sim: level 1  frames 600  score 50  bricks left 16  lost 0  lives 3  ball in field
```

球出界、丢球、没打到砖都算失败，退出码 1。`scripts/linux-smoke.sh` 用它做 Linux x86-64 上的主路径检查。

游戏自己把终端切到 raw 模式，退出时恢复；`scripts/play.sh` 在游戏被打断时兜底。stdin 不是终端时，可玩模式直接退出并提示。

## 物理与 SIMD

场地宽 64 格、高 22 格。终端一个格子高约是宽的两倍，所以竖直距离按半行计：x 从 0 到 64，y 从 0（顶）到 44（底）。砖 8×4（8 格宽、2 格高），挡板 10×2，球半径 0.5。

每秒 50 帧，每帧两个 0.01 s 的子步。球速第一关 26 格/秒，每关加 3。子步内球走 速度 × 0.01 格（第 1 关 0.26），远小于砖的高和挡板的 3 格接触带，不会穿过去。

- **砖块碰撞**：48 块砖的 `x0 x1 y0 y1` 各在一个 `f32` 切片里，一次读 8 块。每条 lane 算球沿 x、y 各插进砖多深（`fast_min`、`fast_max`、减法），取较小者；`hmax` 得到这 8 块里最深的一个，大于 0 才进窄相：从存下来的 8 个深度里挑最深的，把球推出去、按进入的那一面反弹。打碎的砖把 `y0` 挪到 1000，就再也不会碰到。
- **火花**：256 个粒子，位置、速度、寿命各一个切片，每帧 `fma` 更新位置、加重力、减寿命，32 个向量块。
- **分数弹窗**：`Table<Popup>`，`rise_popups` 是普通的结构体字段循环，标了 `@fast_math`，O3 下编译器按列向量化。
- **随机**：发球的五个方向、火花的速度和寿命来自 [`../common/rng.rsn`](../common/rng.rsn)（`stdlib::random` 的 PCG64，`dice::below` 抽方向，`dice::unit` 给 `[0, 1)` 的小数）；`sim` 和测试用固定种子，玩的时候种子取自 `os::getrandom`。

碰撞要的是每条 lane 的深度而不是 lane 掩码，所以用 `fast_min`/`fast_max` 算深度、用 `hmax` 归约。

strict 模式下的几处写法：

- `simd::load` 的越界证明靠契约 `len >= n + 8` 配 `for i in 0..n step 8`，所以切片要比实际元素多 8 个（砖 48 块分配 56，粒子 256 个分配 264）。
- 浮点转格子下标都经过 `cell_of(x, n)`，它带 `ensures(result < n)`：`x as u64` 本身没有可用的区间（见 [ISSUES.md](../docs/ISSUES.md)）。
- 窄相 `hit_brick` 接整块切片和偏移 `i`，契约写 `requires(x0.len >= i + 8u64)`，`x0[i + b]` 直接可证。

## 测试

```bash
$RAISIN test breakout
```

退出码非零即有测试失败。测试检查：格子换算和方向表（单位向量、单调）；SIMD 碰撞核和逐块标量算法在相同输入上给出同样的 8 个深度、同样的最大值；球撞墙、撞顶、掉底扣命并回到挡板；挡板按落点选方向、越过挡板的球不再接；砖挨一下、挨两下、从侧面打、钢板不碎不计数，分数和剩余数跟着变；火花和弹窗的更新和手算一致；自己玩 600 帧不丢球、有砖被打碎、球还在场地里、速度不变；界面把砖、火花、弹窗、球、挡板、边框、比分行画在正确的格子上，第 2 关最右一列贴到墙。
