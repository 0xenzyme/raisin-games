#!/bin/sh
# Build the games and exercise their main paths in a Linux x86-64 container.
#
# Needs Docker with x86-64 emulation (Docker Desktop on Apple Silicon has it) and
# network access, to install `script` inside the container.
#
# Keys are fed in bursts, in single writes, so every key of a burst has to survive
# the game's input handling.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
raisin=${RAISIN:-$root/raisin/targets/x86_backend/raisin_x86/target/release/raisin}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

for game in tetris snake g2048 minesweeper sokoban wordguess sudoku; do
    "$raisin" build "$root/$game/$game.rsn" -o "$out/$game" --cpu scalar
done
# Breakout walks its bricks and sparks with SIMD instructions, which only the AVX2
# target lowers, so it is the one game that needs an AVX2 CPU.
"$raisin" build "$root/breakout/breakout.rsn" -o "$out/breakout" --cpu avx2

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

seen() { # label text
    if grep -q "$2" "/tmp/$1.out"; then
        echo "ok   $3"
    else
        echo "FAIL $3"
        fail=1
    fi
}

# Besides exit codes: the text a game showed, or the bytes of a progress file.
expect() { # label expected actual
    if [ "$2" = "$3" ]; then
        echo "ok   $1"
    else
        echo "FAIL $1: got '$3', expected '$2'"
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
printf '' | ./minesweeper > /dev/null 2>&1; check "minesweeper refuses without a terminal" 2 $?
./minesweeper 4 4 20 > /dev/null 2>&1 < /dev/null; check "minesweeper rejects more mines than cells - 9" 2 $?
printf '' | ./sokoban > /dev/null 2>&1; check "sokoban refuses without a terminal" 2 $?
printf '' | ./wordguess > /dev/null 2>&1; check "wordguess refuses without a terminal" 2 $?
./wordguess /no-such-list > /dev/null 2>&1 < /dev/null; check "wordguess rejects an unreadable word list - 2" 2 $?
printf 'hello\nworld\n' > /tmp/badwords
./wordguess 1 /tmp/badwords > /dev/null 2>&1 < /dev/null; check "wordguess rejects a list without five-letter words - 2" 2 $?
printf '' | ./sudoku > /dev/null 2>&1; check "sudoku refuses without a terminal" 2 $?
./sudoku 1 2 8 > /dev/null 2>&1 < /dev/null; check "sudoku rejects a grid size that is not 4, 9 or 16 - 2" 2 $?

printf '' | ./breakout > /dev/null 2>&1; check "breakout refuses without a terminal" 2 $?

# Breakout's simulation is the game playing itself, without a screen: the paddle
# follows the ball and must not lose one. The same run gives the same line.
./breakout sim 1 600 > /tmp/bosim.out 2>&1 < /dev/null; check "breakout sim, level 1" 0 $?
expect "breakout sim line" "breakout sim: level 1  frames 600  score 50  bricks left 16  lost 0  lives 3  ball in field" "$(cat /tmp/bosim.out)"
./breakout sim 2 600 > /dev/null 2>&1 < /dev/null; check "breakout sim, level 2" 0 $?
./breakout sim 3 1200 > /dev/null 2>&1 < /dev/null; check "breakout sim, level 3" 0 $?
./breakout sim 1 20 > /dev/null 2>&1 < /dev/null; check "breakout sim too short to break a brick - 1" 1 $?

# With a terminal: keys move, pause and quit the games, which restore it on exit.
play t '( sleep 1; printf "\033[D\033[C\033[A\033[B"; sleep 1; printf "p"; sleep 1; printf "p"; sleep 1; printf "q"; sleep 1 )' tetris
check "tetris arrows, pause, resume, quit" 0 $?
seen t PAUSED "tetris reached the pause screen"

play d '( sleep 2; printf "q"; sleep 1 )' tetris demo 2000 100
check "tetris demo stops on q" 0 $?

play bo '( sleep 0.5; printf " "; sleep 1; printf "\033[D\033[DaD"; sleep 1; printf "p"; sleep 0.5; printf "p"; sleep 1; printf "r"; sleep 0.5; printf "n"; sleep 0.5; printf "q"; sleep 0.5 )' breakout play 1
check "breakout launch, move, pause, resume, restart, next level, quit" 0 $?
seen bo PAUSED "breakout reached the pause screen"
seen bo "Level 2" "breakout moved on to level 2"
seen bo "Score 0   Lives OOO   Level 1   Bricks 20" "breakout showed the level it started with"
play bod '( sleep 1; printf "q"; sleep 0.5 )' breakout demo 1 2000
check "breakout demo stops on q" 0 $?
seen bod "plays itself" "breakout demo says that it plays itself"

play s '( sleep 0.2; printf "p"; sleep 0.6; printf "p"; sleep 2.5; printf "r"; sleep 1; printf "q"; sleep 1 )' snake
check "snake pause, resume, game over, restart, quit" 0 $?
seen s PAUSED "snake reached the pause screen"
seen s "GAME OVER" "snake reached game over"

play g '( sleep 0.5; printf "aswd"; sleep 0.5; printf "r"; sleep 0.5; printf "\033[B\033[Aq"; sleep 1 )' g2048
check "2048 slide, restart, quit" 0 $?

# Minesweeper, 4x4. The 3x3 block around the first click stays free of mines.
# With 7 mines that block is every safe cell: one click wins.
printf 12345 > /tmp/best
play mw '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 4 4 7 /tmp/best
check "minesweeper forced win, quit" 0 $?
seen mw WON "minesweeper reached the win screen"
if [ "$(cat /tmp/best)" != 12345 ] && grep -q '^[0-9]*$' /tmp/best; then
    echo "ok   minesweeper stored the new best time ($(cat /tmp/best) ms)"
else
    echo "FAIL minesweeper best time file still reads $(cat /tmp/best)"
    fail=1
fi

# The same win has to work whether the best time file exists or not.
rm -f /tmp/best2
play mw2 '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 4 4 7 /tmp/best2
check "minesweeper win with a best time file that does not exist yet, quit" 0 $?
if grep -q '^[0-9]*$' /tmp/best2 2>/dev/null; then
    echo "ok   minesweeper created the best time file"
else
    echo "FAIL minesweeper did not create the best time file"
    fail=1
fi
play mw3 '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 4 4 7
check "minesweeper win without a best time file, quit" 0 $?

play ml '( sleep 0.5; printf "\033[B\033[Df\033[A\033[A\033[C\033[Cf\033[D\033[B \033[D\033[D \033[A\033[A \033[B \033[A\033[C \033[C \033[C \033[A\033[D\033[D\033[D\033[B\033[B\033[B "; sleep 1; printf "rq"; sleep 0.5 )' minesweeper 4 4 5
check "minesweeper forced loss, flag, restart, quit" 0 $?
seen ml BOOM "minesweeper hit a mine (all keys of the burst were processed)"

# The header of the last frame Sokoban drew.
last_header() { # label
    tr -d '\r' < "/tmp/$1.out" | grep -ao 'level [0-9]*/8  moves [0-9]*  pushes [0-9]*  best [-0-9]*' | tail -1
}

# Sokoban. The burst holds the shortest solution of each of the eight levels,
# found with an independent solver and written in WASD, each followed by `n`.
# The solved levels record 1 4 6 12 15 23 25 25 moves.
play sok '( sleep 0.5; printf "snawddndwasawnssdwwawwaassnwsdwsaaawdddsdwnwaasasdwwddsaaddssawdwanwdwawasasaaawwdsasddawwdsnawdaasdsdsddwwaasawssaawdn"; sleep 1; printf "bbru"; sleep 0.5; printf "q"; sleep 0.5 )' sokoban /tmp/sok-progress
check "sokoban eight levels solved, back, restart, undo, quit" 0 $?
# Eight solved screens; the ninth is the last level staying solved through its `n`.
expect "sokoban showed every level solved" 9 "$(tr -d '\r' < /tmp/sok.out | grep -c SOLVED)"
expect "sokoban last frame is level 6, restarted" "level 6/8  moves 0  pushes 0  best 23" "$(last_header sok)"
progress=$(od -An -tu8 /tmp/sok-progress 2>/dev/null)
expect "sokoban progress file holds the eight best move counts" "1 4 6 12 15 23 25 25" "$(echo $progress)"

play sok2 '( sleep 0.5; printf "nq"; sleep 0.5 )' sokoban /tmp/sok-progress
check "sokoban shows the stored best of a level, quit" 0 $?
seen sok2 "level 2/8  moves 0  pushes 0  best 4" "sokoban read the progress file"

# Level 3: the box is pushed to the left wall and up into the corner above it.
play sk '( sleep 0.5; printf "nndwaasaww"; sleep 0.6; printf "u"; sleep 0.5; printf "w"; sleep 0.4; printf "r"; sleep 0.5; printf "q"; sleep 0.5 )' sokoban
check "sokoban stuck box, undo, redo, restart, quit" 0 $?
expect "sokoban warned about the box in the corner twice" 2 "$(tr -d '\r' < /tmp/sk.out | grep -c 'stuck in a corner')"
expect "sokoban last frame is level 3, restarted" "level 3/8  moves 0  pushes 0  best -" "$(last_header sk)"

play sok3 '( sleep 0.5; printf "sq"; sleep 0.5 )' sokoban
check "sokoban solves a level without a progress file, quit" 0 $?
seen sok3 SOLVED "sokoban reached a solved screen without a progress file"

has() { # label fixed-string description
    if tr -d '\r' < "/tmp/$1.out" | grep -aqF "$2"; then
        echo "ok   $3"
    else
        echo "FAIL $3"
        fail=1
    fi
}

# Word guessing with a four-word list: puzzle 1 is CRANE, puzzle 2 is SLATE.
# Lower-case letters count as capitals.
printf 'CRANE\nSLATE\nCARTE\nPLANT\n' > /tmp/words
play wg '( sleep 0.5; printf "carte\r"; sleep 0.5; printf "cranx\r"; sleep 0.5; printf "\177e\r"; sleep 0.5; printf "nq"; sleep 0.5; printf "\033"; sleep 0.5 )' wordguess 1 /tmp/words
check "wordguess guess, non-word, backspace, win, next word, quit" 0 $?
# CARTE against CRANE: C and E are in place, A and R are elsewhere in the word,
# T is a miss.
has wg "$(printf '\033[42;30m C')" "wordguess painted the C of CARTE as a hit"
has wg "$(printf '\033[43;30m A')" "wordguess painted the A of CARTE as present"
has wg "$(printf '\033[100;97m T')" "wordguess painted the T of CARTE as a miss"
# The same on the keyboard.
has wg "$(printf '\033[43;30mA\033[0m')" "wordguess colored the A key after the first guess"
has wg "$(printf '\033[100;97mT\033[0m')" "wordguess colored the T key after the first guess"
seen wg "NOT IN THE WORD LIST" "wordguess refused CRANX"
has wg "$(printf '\033[47;30m X')" "wordguess showed the typed letters before they were scored"
# CRANX, backspace, E: winning with CRANE in two guesses needs the backspace.
seen wg "GOT IT IN 2" "wordguess was won in two guesses"
# After the win, N starts the next word, where Q is a letter again.
has wg "$(printf '\033[47;30m Q')" "wordguess started the next word on n"

# A short guess is refused and stays on the board; two backspaces clear it. Then six
# guesses that miss: the answer is shown, and Enter starts the next word.
play wg2 '( sleep 0.5; printf "ab\r"; sleep 0.5; printf "\177\177"; sleep 0.3; printf "crane\rcarte\rplant\rcrane\rcarte\rplant\r"; sleep 0.8; printf "\rq"; sleep 0.5; printf "\033"; sleep 0.5 )' wordguess 2 /tmp/words
check "wordguess short guess, backspaces, six misses, next word, quit" 0 $?
seen wg2 "TYPE ALL FIVE LETTERS FIRST" "wordguess refused a two-letter guess"
has wg2 "$(printf '\033[47;30m B')" "wordguess kept the two typed letters after refusing them"
seen wg2 "IT WAS SLATE" "wordguess showed the answer after six misses"
has wg2 "$(printf '\033[47;30m Q')" "wordguess started the next word on Enter"

# The built-in list starts with ABOUT, and a round without a number picks at random.
play wg3 '( sleep 0.5; printf "about\r"; sleep 0.5; printf "\033"; sleep 0.5 )' wordguess 1
check "wordguess built-in list, first puzzle, quit" 0 $?
seen wg3 "GOT IT IN 1" "wordguess built-in puzzle 1 is ABOUT"

play wg4 '( sleep 0.5; printf "\033"; sleep 0.5 )' wordguess /tmp/words
check "wordguess random word from a file list, quit" 0 $?
expect "wordguess numbered the random word" 1 "$(tr -d '\r' < /tmp/wg4.out | grep -ac 'puzzle [1-4] of 4')"

# Sudoku, 4x4, easy puzzle 1: a hint on every cell solves it. The cursor starts in the
# middle and is moved to the top-left corner first; the edges stop it there. Then a hint
# and a step right per cell, and at the end of a row a step down and three to the left.
play su '( sleep 0.5; printf "\033[A\033[A\033[A\033[A\033[D\033[D\033[D\033[D"; sleep 0.3; printf "h\033[Ch\033[Ch\033[Ch\033[C\033[B\033[D\033[D\033[Dh\033[Ch\033[Ch\033[Ch\033[C\033[B\033[D\033[D\033[Dh\033[Ch\033[Ch\033[Ch\033[C\033[B\033[D\033[D\033[Dh\033[Ch\033[Ch\033[Ch\033[C"; sleep 0.5; printf "q"; sleep 0.5 )' sudoku 1 1 4
check "sudoku 4x4 solved with hints, quit" 0 $?
seen su "SOLVED in" "sudoku reached the solved screen"
has su "RAISIN SUDOKU  4x4  easy  puzzle 1" "sudoku showed the grid, the level and the puzzle number"
# Eight of the sixteen cells were free: that many hints were needed.
has su "hints 8" "sudoku counted the hints"

# Sudoku, 9x9, hard puzzle 7. The values typed at the middle cell include one that
# repeats a value of its row, column or box, which turns red.
play su9 '( sleep 0.5; printf "123456789"; sleep 0.5; printf "p"; sleep 0.6; printf "p"; sleep 0.3; printf "r"; sleep 0.3; printf "n"; sleep 0.5; printf "q"; sleep 0.5 )' sudoku 7 3 9
check "sudoku 9x9 type, pause, resume, restart, next, quit" 0 $?
has su9 "$(printf '\033[41;97m')" "sudoku painted a repeating value red"
seen su9 PAUSED "sudoku reached the pause screen"

# Sudoku, 16x16: the values go up to G, and the grid is made in well under the timeout.
play su16 '( sleep 0.5; printf "q"; sleep 0.5 )' sudoku 3 1 16
check "sudoku 16x16 quit" 0 $?
has su16 "RAISIN SUDOKU  16x16  easy  puzzle 3" "sudoku made a 16x16 puzzle"

exit $fail
CONTAINER
