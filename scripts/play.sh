#!/bin/sh
# Run a Raisin game ELF, then restore the previous tty state if the game dies without doing so.
set -eu

if [ "$#" -lt 1 ]; then
    echo "usage: $0 <game-elf> [args...]" >&2
    exit 2
fi

bin=$1
shift

if [ ! -x "$bin" ]; then
    echo "not executable: $bin" >&2
    exit 2
fi

# A game switches stdin to raw mode itself. os::stdin_raw leaves ISIG on, so Ctrl-C
# kills the game with the terminal still raw; the trap below puts it back.
if [ ! -t 0 ]; then
    echo "need a terminal on stdin" >&2
    exit 2
fi

old=$(stty -g)
restore() {
    stty "$old"
    printf '\033[?25h\n'
}
trap restore EXIT INT TERM

"$bin" "$@"
