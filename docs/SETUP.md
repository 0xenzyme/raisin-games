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
$RAISIN test common tetris snake g2048 minesweeper sokoban wordguess sudoku breakout escape gomoku
$RAISIN build tetris/tetris.rsn -o /tmp/tetris --cpu scalar
```

要换一份 `stdlib/` 时用 `--stdlib <dir>` 或环境变量 `RAISIN_STDLIB`。

共享代码在 `common/`：`term.rsn` 是终端读写，`rng.rsn` 是七款游戏共用的随机数（`stdlib::random` 的 PCG64，`seeded`/`below`/`one_in`/`unit`；v1.5 起标准库的采样函数带了 `ensures`，`below`/`unit` 的范围就来自它们），`jsondoc.rsn` 是游戏进度文件用的 JSON 读写器，v1.0.1 起只是 `stdlib::json` 读写函数之上的一层带契约的薄壳（标准库的那几个没有契约，strict 模式用不了），`https.rsn` 是 HTTPS 客户端（TLS 1.3 走 `stdlib::crypto_tls13`，HTTP/1.1 自己写，见 #55）。都是独立模块，各自带测试，`raisin test common` 一起跑；`https.rsn` 的测试在 RefEval 的虚拟 TCP 上单线程演客户端和服务器两方。

`--cpu scalar` 最通用；Linux 上也可试 `avx2` / `avx512`。用到 `simd::*` 的程序只能用后两者（打砖块用 `--cpu avx2`，AVX-512 的产物在多数 CPU 和 Apple Silicon 的转译容器里跑不了）。

## 在哪运行

- 生成的是 Linux x86-64 静态 ELF，要在 Linux x86-64 上跑。
- macOS 上 `raisin test` 只跑 RefEval（输出里 `NativeTest=0`），`raisin run <file> --ref` 同样走 RefEval，适合测纯逻辑；RefEval 不会把游戏画面打到终端，也不真的起线程（子线程那条分支不会跑），这两样只能在 Linux x86-64 上看。
- 手边没有 Linux 机器时，`scripts/linux-smoke.sh` 会构建十款游戏，并在 Docker 的 Linux x86-64 容器里跑通主路径（演示、无终端、按键、暂停、重开、存档、文本输入、出题、SIMD、按名字找东西、UDP 联机对局、加密握手与配对码、未确认通道的超时、每日挑战的结果码校验、HTTPS 拉词表（容器里起 OpenSSL 的 `s_server` 当 TLS 1.3 服务器）、扫雷最大盘面 40x30 装得下 arena、五子棋的棋手线程（回棋、落子后立刻退出）、退出）。打砖块在那里用 `--cpu avx2` 构建，容器要支持 AVX2（Apple Silicon 上 Docker Desktop 的转译容器支持）。它需要 Docker 开着 x86-64 转译；那是转译环境，不是真机。
- 可玩版要求 stdin 是终端，游戏会自己切 raw 模式并在退出时恢复。用 `scripts/play.sh /tmp/<game>` 启动，游戏被打断时它会恢复终端。
- `scripts/linux-native-test.sh` 跑 `@test` 的原生部分：交叉编译一份 Linux 静态的编译器（一次，十几秒，放在 `/tmp/raisin-linux-<提交>`），在同一个容器里对全部游戏跑 `raisin test --cpu auto`，RefEval 的 O0/O2/O3 对原生的 scalar/avx2 逐位比；打砖块单独 `--cpu avx2`。容器是 Rosetta 转译的 x86-64，有 AVX2、没有 AVX-512，所以 `--cpu auto` 认出 `scalar`、`avx2`。汇总行里 `NativeTest` 应是 `RefTest` 的两倍、`Skipped=0`；某个测试在这个 CPU 上跳过时会有一行 `SKIP:`。需要 `rustup target add x86_64-unknown-linux-musl`（一次）。
- 要在容器里测上游自己的东西（比如 `raisin test stdlib --diff --cpu auto`），同一份编译器在 `/tmp/raisin-linux-<提交>/raisin`，把 `raisin/` 挂成只读、加 `--stdlib` 指到它的 `stdlib` 就行；`--diff` 的 C-ABI 探针要容器里有 `cc`（`apk add gcc musl-dev`）。

各游戏自己的参数和按键写在对应目录的 README 里。
