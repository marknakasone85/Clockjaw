#!/bin/zsh
# Mashes the keys while things happen: can you get stuck in the map, the book or a menu? tests/menus.sh [seed ...]
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(1 2 3 4 5 6)
for s in $seeds; do
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --test=menus --profile=test_menus$s --port=$((25600 + s)) --mute --exit-after=1500 </dev/null 2>&1 | grep -E 'FACT|MENU|SCRIPT ERROR|at: .*res' | head -14 &
done
wait
