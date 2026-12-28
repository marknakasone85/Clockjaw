#!/bin/zsh
# Four robot players walk about for eight minutes of game time each: two that run everywhere, two that sneak; three of them start on a later day.
cd "$(dirname "$0")/.."
source tests/turn.sh
OUT="${TMPDIR:-/tmp}/clockjaw-tests"; mkdir -p "$OUT"
for s in "run 7" "run 21 7" "sneak 11 4" "sneak 34 7" "run 55 10"; do
  a=(${=s})
  turn
  nice -n 10 godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=$a[2] --start=${a[3]:-1} --test=soak --style=$a[1] --profile=test_soak_$a[1]$a[2] --port=25951 --mute --exit-after=600 </dev/null > "$OUT/soak_$a[1]$a[2].log" 2>&1 &
done
wait
for f in "$OUT"/soak_*.log; do grep -E "FACT|FAILED |SCRIPT ERROR|^ERROR|at:" "$f" | awk '!seen[$0]++' | head -6; grep -q RESULT "$f" || echo "$f DID NOT FINISH"; done
