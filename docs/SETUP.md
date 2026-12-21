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

因为 [raisin#5](https://github.com/weiyangzen/raisin/issues/5)，`stdlib::` 要从当前工作目录向上找。下面的命令都在本仓库的 `raisin/` 目录执行：

```bash
cd raisin
$RAISIN test ../tetris/tetris.rsn
$RAISIN build ../tetris/tetris.rsn -o /tmp/tetris --cpu scalar
```

`--cpu scalar` 最通用；Linux 上也可试 `avx2` / `avx512`。

## 在哪运行

- 生成的是 Linux x86-64 静态 ELF，要在 Linux x86-64 上跑。
- macOS 上 `raisin run <file> --ref` 走 RefEval，适合测纯逻辑；当前 RefEval 不会把游戏画面打到终端。
- 可玩版依赖终端 raw 模式。启动脚本会设置 `stty`，退出时恢复。

各游戏自己的参数和按键写在对应目录的 README 里。
