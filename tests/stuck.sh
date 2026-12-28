#!/bin/zsh
# Odd situations that might leave you stuck, in several forests, each kind by itself: tests/stuck.sh [seed ...]
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(7 42)
n=0
for s in $seeds; do for p in ${=PARTS:-hut edge tree zip lift harpoon boss rescue shoulders plane city cave mouth}; do
  n=$((n+1))
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --part=$p --test=stuck --profile=test_stuck$n --port=$((25700 + n)) --mute --exit-after=1500 </dev/null 2>&1 | grep -E 'FACT|STUCK|BIKE|SCRIPT ERROR|at:' | head -18 &
done; done
wait
