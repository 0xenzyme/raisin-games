#!/bin/sh
# Run a Raisin game ELF with a raw terminal, then restore the previous tty state.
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

if [ ! -t 0 ] && [ ! -e /dev/tty ]; then
    echo "need a terminal or /dev/tty" >&2
    exit 2
fi

old=$(stty -g < /dev/tty)
restore() {
    stty "$old" < /dev/tty
    printf '\033[?25h\n' > /dev/tty
}
trap restore EXIT INT TERM

stty -icanon -echo min 0 time 0 < /dev/tty
"$bin" "$@"
