#!/bin/sh
# Build the games and exercise their main paths in a Linux x86-64 container.
#
# Needs Docker with x86-64 emulation (Docker Desktop on Apple Silicon has it) and
# network access, to install `script` inside the container.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
raisin=${RAISIN:-$root/raisin/targets/x86_backend/raisin_x86/target/release/raisin}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

for game in tetris snake g2048; do
    "$raisin" build "$root/$game/$game.rsn" -o "$out/$game" --cpu scalar
done

# `play` runs a game in a pty, feeds it keys, and keeps its output in /tmp/<label>.out.
docker run --rm -i --platform linux/amd64 -v "$out:/work:ro" alpine:3.20 sh -s <<'CONTAINER'
apk add --no-cache util-linux-misc >/dev/null 2>&1
cd /work
fail=0

check() { # label expected actual
    if [ "$2" = "$3" ]; then
        echo "ok   $1 (exit $3)"
    else
        echo "FAIL $1: exit $3, expected $2"
        fail=1
    fi
}

play() { # label keys-and-waits [game args...]
    label=$1
    keys=$2
    shift 2
    eval "$keys" | timeout 30 script -qfec "/work/$*" /dev/null > "/tmp/$label.out" 2>&1
}

# Without a terminal: the demo still runs, the playable games refuse.
./tetris demo 12 2 > /dev/null 2>&1; check "tetris demo without a terminal" 0 $?
printf '' | ./tetris > /dev/null 2>&1; check "tetris refuses without a terminal" 2 $?
printf '' | ./snake > /dev/null 2>&1; check "snake refuses without a terminal" 2 $?
printf '' | ./g2048 > /dev/null 2>&1; check "2048 refuses without a terminal" 2 $?

# With a terminal: keys move, pause and quit the games, which restore it on exit.
play t '( sleep 1; printf "\033[D\033[C\033[A\033[B"; sleep 1; printf "p"; sleep 1; printf "p"; sleep 1; printf "q"; sleep 1 )' tetris
check "tetris arrows, pause, resume, quit" 0 $?
if grep -q PAUSED /tmp/t.out; then
    echo "ok   tetris reached the pause screen"
else
    echo "FAIL tetris never paused (arrow keys misread as quit?)"
    fail=1
fi

play d '( sleep 2; printf "q"; sleep 1 )' tetris demo 2000 100
check "tetris demo stops on q" 0 $?

play s '( sleep 0.2; printf "p"; sleep 0.6; printf "p\033[A"; sleep 3; printf "r"; sleep 1; printf "q"; sleep 1 )' snake
check "snake pause, resume, arrow, restart, quit" 0 $?
for screen in PAUSED "GAME OVER"; do
    if grep -q "$screen" /tmp/s.out; then
        echo "ok   snake reached the $screen screen"
    else
        echo "FAIL snake never reached the $screen screen"
        fail=1
    fi
done

play g '( sleep 0.5; printf "aswd"; sleep 0.5; printf "r"; sleep 0.5; printf "\033[B\033[Aq"; sleep 1 )' g2048
check "2048 slide, restart, quit" 0 $?

exit $fail
CONTAINER
