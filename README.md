# Raisin Games

用 [Raisin](https://github.com/weiyangzen/raisin)（`.rsn`）语言写的小游戏合集 —— 探索 Raisin v0.3 工具链做游戏能走多远。

## 游戏列表

| 游戏 | 目录 | 说明 |
| --- | --- | --- |
| Raisin Tetris | [`tetris/`](tetris/) | 终端俄罗斯方块：ANSI 渲染、自动演示（v0.3 暂无 stdin / 时钟内建） |

## 通用构建方式

每个游戏目录下有自己的 README（文件说明、构建、运行、测试）。共同前提：

- Raisin v0.3 编译器：从 [weiyangzen/raisin](https://github.com/weiyangzen/raisin) 构建（`cargo build --release --manifest-path targets/x86_backend/raisin_x86/Cargo.toml`）
- 生成的 ELF 只能在 Linux x86-64 上运行
- 需在 raisin 仓库根目录下执行 `raisin` 才能解析 `stdlib::`（v0.3 限制，见 [raisin#5](https://github.com/weiyangzen/raisin/issues/5)）
