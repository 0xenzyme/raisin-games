#!/bin/sh
# Run the games' tests natively on Linux x86-64: RefEval at O0/O2/O3 against the
# compiled code for every CPU the container has, through `raisin test`.
#
# On macOS `raisin test` only runs RefEval. This cross-builds the compiler as a
# static Linux binary (once; about 15 s), keeps it under /tmp, and runs the same
# test list in the alpine container that `linux-smoke.sh` uses. With Docker
# Desktop on Apple Silicon the container is Rosetta's x86-64 (AVX2, no
# AVX-512), so `--cpu auto` picks scalar and avx2 there.
#
# Needs the Rust musl target (`rustup target add x86_64-unknown-linux-musl`).
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
sha=$(git -C "$root/raisin" rev-parse --short HEAD)
dir=/tmp/raisin-linux-$sha
bin=$dir/raisin

if [ ! -x "$bin" ]; then
    mkdir -p "$dir"
    linker=$(rustup which rustc | sed 's:/bin/rustc::')/lib/rustlib/aarch64-apple-darwin/bin/rust-lld
    if [ ! -x "$linker" ]; then
        echo "no rust-lld in the rustup toolchain; set linker= yourself" >&2
        exit 2
    fi
    target_dir=$dir/target
    CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_LINKER=$linker \
    RUSTFLAGS="-C link-self-contained=yes" \
    cargo build --release --target x86_64-unknown-linux-musl \
        --manifest-path "$root/raisin/targets/x86_backend/raisin_x86/Cargo.toml" \
        --target-dir "$target_dir" >&2
    cp "$target_dir/x86_64-unknown-linux-musl/release/raisin" "$bin"
    rm -rf "$target_dir"
fi

# Breakout uses v8f32, which the scalar target cannot lower: avx2 there.
# The output goes through a file so that a failing `raisin test` fails this script.
out=$(mktemp)
trap 'rm -f "$out"' EXIT
rc=0
docker run --rm --platform linux/amd64 -v "$dir:/rrl:ro" -v "$root/raisin:/rr:ro" -v "$root:/games:ro" \
    alpine:3.20 sh -c '
cd /tmp
/rrl/raisin test /games/common /games/tetris /games/snake /games/g2048 /games/minesweeper /games/sokoban \
    /games/wordguess /games/sudoku /games/escape /games/gomoku --cpu auto --stdlib /rr/stdlib || exit $?
/rrl/raisin test /games/breakout --cpu avx2 --stdlib /rr/stdlib' > "$out" 2>&1 || rc=$?
grep -v '^SKIP: ' "$out" || true
exit $rc
