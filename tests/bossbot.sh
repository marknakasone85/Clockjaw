#!/bin/zsh
# Robots with quick, normal and slow reactions fight The Swallower on their own: tests/bossbot.sh [easy|normal|hard]
cd "$(dirname "$0")/.."
source tests/turn.sh
n=0
for r in 0.4 0.7 0.7 1.1 1.1 1.5; do
  n=$((n+1))
  turn
  godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$((n * 13)) --difficulty=${1:-normal} --react=$r --test=bossbot --profile=test_bossbot$n --port=$((25960 + n)) --mute --exit-after=420 </dev/null 2>&1 | grep -E 'FACT|SCRIPT ERROR|at:' | head -6 &
done
wait
