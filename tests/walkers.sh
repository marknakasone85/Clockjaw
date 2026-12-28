#!/bin/zsh
# Do the creatures get stuck on cabins, tents, huts or the elevator? tests/walkers.sh [seed ...]
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(7 42 11 101)
for s in $seeds; do
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --test=walkers --profile=test_walk$s --port=$((25200 + s)) --mute --exit-after=1500 </dev/null 2>&1 | grep -E 'FACT|LOST|SCRIPT ERROR|at: .*res' | head -12 &
done
wait
