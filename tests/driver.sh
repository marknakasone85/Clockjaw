#!/bin/zsh
# Bad drivers in several forests: does the buggy or the bike ever get wedged for good? tests/driver.sh [seed seed ...]
cd "$(dirname "$0")/.."
source tests/turn.sh
seeds=("$@"); (( $# )) || seeds=(7 11 23 42 101 777)
for s in $seeds; do
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$s --test=driver --profile=test_drive$s --port=$((25100 + s % 400)) --mute --exit-after=900 </dev/null 2>&1 | grep -E 'FACT|SCRIPT ERROR|at:' | head -8 &
done
wait
