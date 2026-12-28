#!/bin/zsh
# Somebody who only does what the screen says: do the directions get you anywhere? tests/obey.sh [seed ...]   (LONG=1800 for longer)
# CITY=1: they've just landed in the city. CAVE=1: in front of a cave with a pickaxe. MINE=1: the old mine, with a pistol and a shotgun, all the way to the end
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(7 42 11)
OUT="${TMPDIR:-/tmp}/clockjaw-tests"; mkdir -p "$OUT"
for s in $seeds; do
  turn
  nice -n 5 godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --test=obey --long=${LONG:-900} ${ALL:+--all} ${TRY:+--try=$TRY} ${CITY:+--city} ${RING:+--ring} ${CAVE:+--cave} ${MINE:+--mine} --profile=test_obey$s --port=$((25800 + s % 100)) --mute --exit-after=$((${LONG:-900} + 200)) </dev/null > "$OUT/obey_$s.log" 2>&1 &
done
wait
for s in $seeds; do grep -E "FACT|FAILED|SCRIPT ERROR|at: .*res" "$OUT/obey_$s.log" | awk '!seen[$0]++' | head -8; done
