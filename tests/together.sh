#!/bin/zsh
# Two copies of the game on this computer, playing together (no windows, no sound, in real time: under a minute).
# Five games, one after the other (JOBS=5: at once): one with everything in it, one with The Swallower, one with the old plane,
# one in the dead city and one in the caves.
#   tests/together.sh [boss | all | plane | city | cave]
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/clockjaw-tests"; mkdir -p "$OUT"
PORT=$((25000 + RANDOM % 400))
pair() {          # host's test, friend's test, port
  local P=$3
  godot --headless --max-fps 60 --path . -- --host --port=$P --no-foes --seed=7 --test=$1 --profile=test_$1 --name=Boss --mute --exit-after=100 </dev/null > "$OUT/$1.log" 2>&1 &
  sleep 2
  godot --headless --max-fps 60 --path . -- --join=127.0.0.1 --port=$P --test=$2 --profile=test_$2 --name=Pal --mute --exit-after=96 </dev/null > "$OUT/$2.log" 2>&1 &
  wait
}
tests=()
source tests/turn.sh; JOBS=${JOBS:-1}          # (one game at a time: each is two copies)
[[ -z "$1" || "$1" == all ]] && { tests+=(host friend); turn; pair host friend $PORT & }
[[ -z "$1" || "$1" == boss ]] && { tests+=(host_boss friend_boss); turn; pair host_boss friend_boss $((PORT + 450)) & }
[[ -z "$1" || "$1" == plane ]] && { tests+=(host_plane friend_plane); turn; pair host_plane friend_plane $((PORT + 900)) & }
[[ -z "$1" || "$1" == city ]] && { tests+=(host_city friend_city); turn; pair host_city friend_city $((PORT + 1350)) & }
[[ -z "$1" || "$1" == cave ]] && { tests+=(host_cave friend_cave); turn; pair host_cave friend_cave $((PORT + 1800)) & }
wait
bad=0
for t in $tests; do
  echo "== $t"
  grep -E '^(FAILED|RESULT)|SCRIPT ERROR|^ERROR|at:' "$OUT/$t.log" | grep -vE 'PagedAllocator|leaked at exit|core/object|~Dependency' | awk '!seen[$0]++' | head -14
  grep -q "RESULT $t: .* 0 FAILED" "$OUT/$t.log" || bad=1
done
for e in "" _city _cave; do
[[ -z "$1" || ( "$1" == all && -z "$e" ) || ( -n "$1" && "$e" == "_$1" ) ]] || continue
A=$(grep '^HOST ' "$OUT/host$e.log" | sed 's/^HOST *//'); B=$(grep '^FRIEND ' "$OUT/friend$e.log" | sed 's/^FRIEND *//')
[[ -n "$A" && "$A" == "$B" ]] && echo "both computers agree about everything ${e#_}" || { echo "THEY DON'T AGREE ${e}"; echo "$A"; echo "$B"; bad=1; }
done
exit $bad
