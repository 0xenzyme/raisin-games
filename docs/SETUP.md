# 编译与运行

## 编译器

工作副本是本仓库里的 `raisin/` 软链接，指向我们的 fork checkout。

```bash
# 首次：若还没有软链接
ln -s /Users/liuyj/vendor/lang/raisin raisin

# 同步上游到 fork
git -C raisin fetch upstream
git -C raisin merge --ff-only upstream/main
git -C raisin push origin main
```

远程约定：

- `origin` → `https://github.com/0xenzyme/raisin.git`
- `upstream` → `https://github.com/weiyangzen/raisin`

构建编译器：

```bash
cd raisin
cargo build --release --manifest-path targets/x86_backend/raisin_x86/Cargo.toml
export RAISIN=$PWD/targets/x86_backend/raisin_x86/target/release/raisin
```

## 编译游戏

`raisin` 从自己的可执行文件位置向上找 `stdlib/`，所以在仓库根目录执行即可：

```bash
cd /path/to/raisin-games
export RAISIN=/path/to/raisin/targets/x86_backend/raisin_x86/target/release/raisin
$RAISIN test common tetris snake g2048 minesweeper sokoban wordguess sudoku breakout
$RAISIN build tetris/tetris.rsn -o /tmp/tetris --cpu scalar
```

要换一份 `stdlib/` 时用 `--stdlib <dir>` 或环境变量 `RAISIN_STDLIB`。

`--cpu scalar` 最通用；Linux 上也可试 `avx2` / `avx512`。用到 `simd::*` 的程序只能用后两者（打砖块用 `--cpu avx2`，AVX-512 的产物在多数 CPU 和 Apple Silicon 的转译容器里跑不了）。

## 在哪运行

- 生成的是 Linux x86-64 静态 ELF，要在 Linux x86-64 上跑。
- macOS 上 `raisin test` 只跑 RefEval（输出里 `NativeTest=0`），`raisin run <file> --ref` 同样走 RefEval，适合测纯逻辑；RefEval 不会把游戏画面打到终端。
- 手边没有 Linux 机器时，`scripts/linux-smoke.sh` 会构建八款游戏，并在 Docker 的 Linux x86-64 容器里跑通主路径（演示、无终端、按键、暂停、重开、存档、文本输入、出题、SIMD、退出）。打砖块在那里用 `--cpu avx2` 构建，容器要支持 AVX2（Apple Silicon 上 Docker Desktop 的转译容器支持）。它需要 Docker 开着 x86-64 转译；那是转译环境，不是真机。
- 可玩版要求 stdin 是终端，游戏会自己切 raw 模式并在退出时恢复。用 `scripts/play.sh /tmp/<game>` 启动，游戏被打断时它会恢复终端。

各游戏自己的参数和按键写在对应目录的 README 里。
