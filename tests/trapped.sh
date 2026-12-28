#!/bin/zsh
# Drops test people all over several forests and sees who can't get out: tests/trapped.sh [seed seed ...]  (CITY=1: in the dead city, CAVE=1: down in the caves, MOUTH=1: only the rocks round their mouths, closely). JOBS=6: so many at a time (else 3)
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(7 11 23 42 101 777)
for s in $seeds; do
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --test=trapped --profile=test_trap$s --port=$((25500 + s % 400)) --mute --exit-after=2000 ${TRAP:+--trap} ${CITY:+--city} ${CAVE:+--cave} ${MOUTH:+--mouth} </dev/null 2>&1 | grep --line-buffered -E 'TRAP|FACT|LOOK|SCRIPT ERROR|at:' &
done
wait
