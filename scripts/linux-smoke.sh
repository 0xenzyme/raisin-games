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

for game in tetris snake g2048 minesweeper sokoban wordguess sudoku escape gomoku; do
    "$raisin" build "$root/$game/$game.rsn" -o "$out/$game" --cpu scalar
done
# Breakout walks its bricks and sparks with SIMD instructions, which only the AVX2
# target lowers, so it is the one game that needs an AVX2 CPU.
"$raisin" build "$root/breakout/breakout.rsn" -o "$out/breakout" --cpu avx2

# `play` runs a game in a pty, feeds it keys, and keeps its output in /tmp/<label>.out.
docker run --rm -i --platform linux/amd64 -v "$out:/work:ro" alpine:3.20 sh -s <<'CONTAINER'
apk add --no-cache util-linux-misc openssl >/dev/null 2>&1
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
# The largest board fits the arena, mines and all: a first click places them and the
# game keeps running until q.
play mxb '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 40 30 200
check "minesweeper largest board, first click, quit" 0 $?
seen mxb "mines=200" "minesweeper showed the largest board's mine count"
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
# A best-time file of an earlier version, a bare number, is no record: the
# first win writes the JSON file over it.
printf 12345 > /tmp/best
play mw '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 4 4 7 /tmp/best
check "minesweeper forced win, quit" 0 $?
seen mw WON "minesweeper reached the win screen"
if grep -q '"best":{"4x4/7":[0-9]*}}$' /tmp/best; then
    echo "ok   minesweeper stored the new best time ($(cat /tmp/best))"
else
    echo "FAIL minesweeper best time file still reads $(cat /tmp/best)"
    fail=1
fi
# A win on another board keeps the first one's time.
play mw4 '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 5 4 11 /tmp/best
check "minesweeper forced win on another board, quit" 0 $?
if grep -q '"best":{"5x4/11":[0-9]*,"4x4/7":[0-9]*}}$' /tmp/best; then
    echo "ok   minesweeper kept the other board's best time ($(cat /tmp/best))"
else
    echo "FAIL minesweeper best time file reads $(cat /tmp/best)"
    fail=1
fi

# The same win has to work whether the best time file exists or not.
rm -f /tmp/best2
play mw2 '( sleep 0.5; printf " "; sleep 0.5; printf "q"; sleep 0.5 )' minesweeper 4 4 7 /tmp/best2
check "minesweeper win with a best time file that does not exist yet, quit" 0 $?
if grep -q '^{"best":{"4x4/7":[0-9]*}}$' /tmp/best2 2>/dev/null; then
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
expect "sokoban progress file holds the eight best move counts" '{"best":[1,4,6,12,15,23,25,25]}' "$(cat /tmp/sok-progress)"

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

# The daily challenge: one word a day from the date, and a result code the game can
# check. 2026-12-25 is PHONE in the built-in list; the reference codes were worked out
# the same way in Python.
./wordguess daily check RWD-20261228-3-593573f9c46b > /tmp/wgd.out 2>&1 < /dev/null
check "wordguess daily check, a win in three" 0 $?
expect "wordguess daily check says valid" "wordguess daily 2026-12-28: won in 3, valid" "$(cat /tmp/wgd.out)"
./wordguess daily check RWD-20261228-0-d09bcd38dec6 > /tmp/wgd.out 2>&1 < /dev/null
check "wordguess daily check, a loss" 0 $?
expect "wordguess daily check says lost, valid" "wordguess daily 2026-12-28: lost, valid" "$(cat /tmp/wgd.out)"
./wordguess daily check RWD-20261228-4-593573f9c46b > /dev/null 2>&1 < /dev/null
check "wordguess daily check, the guesses changed" 1 $?
./wordguess daily check RWD-20261229-3-593573f9c46b > /dev/null 2>&1 < /dev/null
check "wordguess daily check, another day's tag" 1 $?
# A code made with another list does not check against the built-in one, and does
# against its own: 2026-12-25 is CRANE in the four-word list above.
./wordguess daily check RWD-20261225-2-eef58145f138 > /dev/null 2>&1 < /dev/null
check "wordguess daily check, another list's code" 1 $?
./wordguess daily check RWD-20261225-2-eef58145f138 /tmp/words > /tmp/wgd3.out 2>&1 < /dev/null
check "wordguess daily check with its own list" 0 $?
expect "wordguess daily check with its own list says valid" "wordguess daily 2026-12-25: won in 2, valid" "$(cat /tmp/wgd3.out)"
./wordguess daily check nonsense > /dev/null 2>&1 < /dev/null
check "wordguess daily check, not a code" 1 $?
./wordguess daily check > /dev/null 2>&1 < /dev/null
check "wordguess daily check without a code" 2 $?
./wordguess daily 2026-13-01 > /dev/null 2>&1 < /dev/null
check "wordguess daily with a date that is not one" 2 $?
play wgd '( sleep 0.5; printf "PHONE\r"; sleep 0.8; printf "\033"; sleep 0.5 )' wordguess daily 2026-12-25
check "wordguess daily, won, quit" 0 $?
seen wgd "DAILY 2026-12-25" "wordguess daily named the day"
seen wgd "GOT IT IN 1" "wordguess daily was won in one"
seen wgd "RESULT CODE  RWD-20261225-1-50510cd40af4" "wordguess daily showed its result code"
./wordguess daily check "$(tr -d '\r' < /tmp/wgd.out | grep -ao 'RWD-[0-9]*-[0-9]-[0-9a-f]*' | tail -n 1)" > /tmp/wgd2.out 2>&1 < /dev/null
check "wordguess daily check, the code from the screen" 0 $?
expect "wordguess daily check, the screen's code says won in one" "wordguess daily 2026-12-25: won in 1, valid" "$(cat /tmp/wgd2.out)"
play wgl '( sleep 0.5; printf "crane\rslate\rplant\rabout\ryouth\rzebra\r"; sleep 0.8; printf "\r"; sleep 0.5; printf "\033"; sleep 0.5 )' wordguess daily 2026-12-25
check "wordguess daily, lost, leave" 0 $?
seen wgl "IT WAS PHONE" "wordguess daily showed the word after six misses"
seen wgl "RESULT CODE  RWD-20261225-0-0a10d1a22cbc" "wordguess daily showed the code of a loss"
play wgt '( sleep 0.5; printf "\033"; sleep 0.5 )' wordguess daily
check "wordguess daily today, quit" 0 $?
seen wgt "DAILY $(date +%Y-%m-%d)" "wordguess daily named today"
# Today's challenge with a statistics file: played once. The six guesses end the
# game either way; the file records it, the final screen shows the statistics, and
# a second start, which needs no terminal, says it was played, with the code.
rm -f /tmp/wgstats
play wgs '( sleep 0.5; printf "crane\rcarte\rplant\rcrane\rcarte\rplant\r"; sleep 0.8; printf "\rq"; sleep 0.5; printf "\033"; sleep 0.5 )' wordguess daily /tmp/wgstats /tmp/words
check "wordguess daily with a statistics file, quit" 0 $?
# Whether the day's word is among the guesses depends on the day: won or lost.
seen wgs "STATISTICS   played 1" "wordguess showed the statistics after the game"
if grep -q '^{"played":1,"won":[01],"streak":[01],"max":[01],"dist":\[[0-9,]*\],"daily":"'"$(date +%Y-%m-%d)"'"' /tmp/wgstats 2>/dev/null; then
    echo "ok   wordguess recorded the game in the statistics file ($(cat /tmp/wgstats))"
else
    echo "FAIL wordguess statistics file reads $(cat /tmp/wgstats 2>/dev/null)"
    fail=1
fi
./wordguess daily /tmp/wgstats /tmp/words > /tmp/wgs2.out 2>&1 < /dev/null
check "wordguess daily a second time needs no terminal" 0 $?
seen wgs2 "already played today," "wordguess refused today's challenge a second time"
seen wgs2 "RESULT CODE  RWD-" "wordguess showed the code of the game already played"
seen wgs2 "STATISTICS   played 1" "wordguess showed the statistics of the game already played"
./wordguess daily 2026-12-25 /tmp/wgstats /tmp/words > /dev/null 2>&1 < /dev/null
check "wordguess daily of another day with the file is played, not refused" 2 $?

# The word list over HTTPS: OpenSSL's s_server speaks TLS 1.3 with a self-signed P-256
# certificate, and the game takes the list only from the certificate whose SHA-256 is
# the pin. A wrong pin, a closed port, a name for the address, and the game without a
# terminal are each refused; then the fetched list is played.
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout /tmp/wgkey.pem -out /tmp/wgcert.pem -subj "/CN=words.local" -days 2 >/dev/null 2>&1
pin=$(openssl x509 -in /tmp/wgcert.pem -outform DER | sha256sum | cut -d' ' -f1)
( cd / && openssl s_server -accept 8443 -cert /tmp/wgcert.pem -key /tmp/wgkey.pem -tls1_3 -alpn http/1.1 -WWW -quiet </dev/null >/tmp/wgsrv.out 2>&1 ) &
wgsrv=$!
sleep 1
./wordguess fetch 127.0.0.1 8443 words.local /tmp/words "$pin" list > /tmp/wgf.out 2>&1 < /dev/null
check "wordguess fetch list" 0 $?
expect "wordguess fetch printed the list" "$(cat /tmp/words)" "$(cat /tmp/wgf.out)"
./wordguess fetch 127.0.0.1 8443 words.local /tmp/words 0000000000000000000000000000000000000000000000000000000000000000 list > /tmp/wgf2.out 2>&1 < /dev/null
check "wordguess fetch with a wrong pin - 2" 2 $?
seen wgf2 "the certificate is not the one pinned" "wordguess fetch refused a certificate that is not the pinned one"
./wordguess fetch 127.0.0.1 8444 words.local /tmp/words "$pin" list > /tmp/wgf3.out 2>&1 < /dev/null
check "wordguess fetch from a closed port - 2" 2 $?
seen wgf3 "connection refused" "wordguess fetch said the port was closed"
./wordguess fetch words.local 8443 words.local /tmp/words "$pin" list > /dev/null 2>&1 < /dev/null
check "wordguess fetch with a name for the address - 2" 2 $?
./wordguess fetch 127.0.0.1 8443 words.local /tmp/words "$pin" > /dev/null 2>&1 < /dev/null
check "wordguess fetch without a terminal - 2" 2 $?
play wgf '( sleep 0.5; printf "crane\r"; sleep 0.8; printf "\033"; sleep 0.5 )' wordguess fetch 127.0.0.1 8443 words.local /tmp/words "$pin"
check "wordguess fetch, play, quit" 0 $?
seen wgf "WORD GUESS   puzzle [1-4] of 4" "wordguess played the fetched list"
kill $wgsrv 2>/dev/null
wait $wgsrv 2>/dev/null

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

# Escape's `solve` is the way out without a screen; the same run gives the same line.
./escape solve > /tmp/esc.out 2>&1 < /dev/null; check "escape solve" 0 $?
expect "escape solve line" "escape solve: escaped in 29 moves" "$(cat /tmp/esc.out)"
printf '' | ./escape > /dev/null 2>&1; check "escape refuses without a terminal" 2 $?

# The demo types the whole walkthrough by itself and leaves.
timeout 30 script -qfec "/work/escape demo" /dev/null > /tmp/ed.out 2>&1 < /dev/null
check "escape demo" 0 $?
seen ed "You escaped in 29 moves." "escape demo found the way out"
expect "escape demo typed every line of the walkthrough" 29 "$(tr -d '\r' < /tmp/ed.out | grep -ac '^> ')"

# Typed commands: upper case comes out lower, a thing that is no thing is quoted, a
# thing not found yet loses its article, Backspace edits a line, and quit leaves.
play esc '( sleep 0.5; printf "Open Cupboard\r"; sleep 0.5; printf "dial 1871\r"; sleep 0.3; printf "north\ropen cupboard\rtake candx\177le\r"; sleep 0.5; printf "TAKE MATCHES\r"; sleep 0.3; printf "i\r"; sleep 0.3; printf "hint\r"; sleep 0.3; printf "quit\r"; sleep 0.5 )' escape
check "escape typed commands, quit" 0 $?
seen esc "You see no 'cupboard' here." "escape quoted a thing that is no thing"
seen esc "You see no steel safe here." "escape named a thing not found yet without its article"
seen esc "You take a candle." "escape took the candle after a backspace"
seen esc "You take a box of matches." "escape lower-cased a command in capitals"
seen esc "You are carrying: a box of matches, a candle." "escape listed the pack"
seen esc "The cellar is pitch dark." "escape gave the first hint"

# The way out typed as the walkthrough has it, then Enter plays again from the hall,
# restart goes back there too, and quit leaves.
play esc2 '( sleep 0.5; printf "go north\ropen cupboard\rtake candle\rtake matches\rlight candle\rgo down\rgo up\rgo south\rgo up\rexamine bed\rtake crowbar\rgo down\rgo north\rgo down\rpry crate\rtake brass key\rgo up\rgo south\rgo east\ropen desk\rread letter\rread logbook\rexamine painting\rmove painting\renter 1871\rtake iron key\rgo west\runlock front door\rgo south\r"; sleep 1; printf "\r"; sleep 0.5; printf "restart\r"; sleep 0.3; printf "quit\r"; sleep 0.5 )' escape
check "escape way out, play again, restart, quit" 0 $?
seen esc2 "You escaped in 29 moves." "escape reached the way out by typed commands"
seen esc2 "Enter to play again, q to leave." "escape offered another round"
seen esc2 "You are back at the start." "escape restarted"
# The hall opens the game, four walkthrough moves return to it (south from the
# kitchen, down from the bedroom, south again, west from the study), and so do the
# replay and the restart.
expect "escape showed the hall at every start" 7 "$(tr -d '\r' < /tmp/esc2.out | grep -ac '^Hall$')"

# Gomoku: the heuristic player against itself, headless, with a report per game.
./gomoku sim 3 9 > /tmp/gs.out 2>&1 < /dev/null
check "gomoku sim" 0 $?
expect "gomoku sim reports three games and the tally" \
    "game 1: black wins after 33 moves|game 2: white wins after 34 moves|game 3: black wins after 33 moves|games 3 on 9x9: black 2, white 1, draws 0|" \
    "$(tr -d '\r' < /tmp/gs.out | tr '\n' '|')"
./gomoku > /dev/null 2>&1 < /dev/null
check "gomoku without a mode" 2 $?
./gomoku hotseat 4 > /dev/null 2>&1 < /dev/null
check "gomoku refuses a board of 4" 2 $?
printf '' | ./gomoku hotseat > /dev/null 2>&1
check "gomoku refuses without a terminal" 2 $?

# Over the network: a guest that nobody answers gives up after five seconds.
./gomoku join 127.0.0.1 65001 auto > /tmp/gj.out 2>&1 < /dev/null
check "gomoku join with no host" 1 $?
seen gj "gomoku: no answer" "gomoku join said that nobody answered"
# A guest that knocks, is given the host's key and then never confirms the channel:
# the host gives up after five seconds. `nc` stands in for that guest, from one port.
timeout 12 ./gomoku host 47870 9 auto > /tmp/ghc.out 2>&1 < /dev/null &
ghc=$!
sleep 0.3
printf 'HELLO' | timeout 3 nc -u -p 47879 -w 1 127.0.0.1 47870 > /tmp/knock.out 2>&1
printf 'KEY ccff0632e14930f04cb2d70daba57556b419b43e142661a7f2d795434d133278' | timeout 3 nc -u -p 47879 -w 1 127.0.0.1 47870 > /dev/null 2>&1
wait $ghc
check "gomoku host gives up on an unconfirmed channel" 1 $?
seen ghc "gomoku: the other player did not confirm the channel" "gomoku host said that the guest never confirmed the channel"
expect "gomoku host answered the knock with its key" "WELCOME 9 " "$(head -c 10 /tmp/knock.out)"
./gomoku host 47871 9 auto > /tmp/gsh.out 2>&1 < /dev/null &
ghost=$!
sleep 0.5
./gomoku host 47871 9 auto > /dev/null 2>&1 < /dev/null
check "gomoku host on a taken port" 2 $?
./gomoku join 127.0.0.1 47871 auto > /tmp/gg.out 2>&1 < /dev/null &
gguest=$!
wait $ghost
check "gomoku host, automatic game" 0 $?
wait $gguest
check "gomoku join, automatic game" 0 $?
seen gsh "gomoku: waiting for a guest on UDP port 47871" "gomoku host named its port"
expect "gomoku host and guest agree on the game" "gomoku: black wins after 33 moves|" "$(tr -d '\r' < /tmp/gsh.out | grep 'moves' | tr '\n' '|')"
expect "gomoku guest saw the same game" "gomoku: black wins after 33 moves|" "$(tr -d '\r' < /tmp/gg.out | grep 'moves' | tr '\n' '|')"

# Two at one keyboard: black's row of five along row 5 while white plays column A and
# B7, with one stone refused on a taken cell on the way; the winning stone taken back
# and placed again; another game; leave. The cursor starts on E5.
play gh '( sleep 1.5; printf " \x1b[D\x1b[D\x1b[D\x1b[D\x1b[A\x1b[A\x1b[A\x1b[A \x1b[C\x1b[C\x1b[C\x1b[C\x1b[B\x1b[B\x1b[B\x1b[B\x1b[C \x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[B \x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[A\x1b[C \x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[B\x1b[B \x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[A\x1b[A\x1b[D \x1b[C \x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[B\x1b[B \x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[A\x1b[A "; sleep 0.8; printf "u"; sleep 0.5; printf "\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[C\x1b[A\x1b[A "; sleep 0.5; printf "r"; sleep 0.5; printf "q"; sleep 0.3 )' gomoku hotseat
check "gomoku hot-seat, typed" 0 $?
seen gh "GOMOKU 9x9   TWO AT ONE KEYBOARD" "gomoku hot-seat named itself"
seen gh "Black wins." "gomoku hot-seat: black's row of five won"
seen gh "That cell is taken." "gomoku hot-seat refused a taken cell"
seen gh "White to move." "gomoku hot-seat passed the move to white"
expect "gomoku hot-seat ended on an empty board" "Black to move." "$(tail -c 400 /tmp/gh.out | grep -ao 'Black to move\.\|Black wins\.\|White to move\.' | tail -n 1)"

# Against the heuristic player: a stone, an answer; a stone, an answer; take both back.
# The answers come from a worker thread: the screen says so while it thinks, and the
# game waits for it when the player leaves right after a stone.
play ga '( sleep 1.5; printf " "; sleep 1.5; printf "\x1b[D "; sleep 1.5; printf "u"; sleep 0.5; printf "q"; sleep 0.3 )' gomoku ai
check "gomoku against the heuristic player, typed" 0 $?
seen ga "YOU: BLACK   HEURISTIC: WHITE" "gomoku ai named the colours"
seen ga "The heuristic player is thinking" "gomoku ai handed a move to the worker thread"
expect "gomoku ai answered both stones" "answered" "$( [ "$(grep -an 'thinking' /tmp/ga.out | tail -n 1 | cut -d: -f1)" -lt "$(grep -an 'Black to move' /tmp/ga.out | tail -n 1 | cut -d: -f1)" ] && echo answered || echo silent )"
play gq '( sleep 1.5; printf " q"; sleep 0.5 )' gomoku ai
check "gomoku ai, leaving right after a stone" 0 $?
seen gq "The heuristic player is thinking" "gomoku ai had handed the move to the worker thread"

# Over the network with a terminal: the host plays black by keyboard, the guest's
# stones come from the heuristic player; once the keys are agreed both screens show
# the same pairing code; the host leaves, and the guest follows.
( sleep 25 ) | timeout 30 script -qfec "/work/gomoku join 127.0.0.1 47872 auto" /dev/null > /tmp/gng.out 2>&1 &
gng=$!
play gnh '( sleep 1.5; printf " "; sleep 1.5; printf "\x1b[D "; sleep 1.5; printf "q"; sleep 0.5 )' gomoku host 47872 9
check "gomoku host, typed" 0 $?
wait $gng
check "gomoku guest left after the host" 0 $?
seen gnh "HOST   UDP PORT 47872" "gomoku host named its port on the screen"
seen gnh "Waiting for the other player's white" "gomoku host waited for the guest's stone"
seen gnh "Your move, black." "gomoku host was told when to move"
expect "gomoku host showed one pairing code" 1 "$(tr -d '\r' < /tmp/gnh.out | grep -ao 'PAIR [0-9a-f]*' | sort -u | grep -c .)"
expect "gomoku guest showed the same pairing code" "$(tr -d '\r' < /tmp/gnh.out | grep -ao 'PAIR [0-9a-f]*' | sort -u)" \
    "$(tr -d '\r' < /tmp/gng.out | grep -ao 'PAIR [0-9a-f]*' | sort -u)"

exit $fail
CONTAINER
