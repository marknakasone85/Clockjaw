#!/bin/zsh
# How smoothly each picture setting runs: tests/perf.sh <folder>
cd "$(dirname "$0")/.."
mkdir -p "$1"
L="$1/perf.log"
rm -f "$L"          # (an old one would look like this run had finished)
godot --path . --resolution 1600x900 --position ${POS:-40,40} -- --solo --no-foes --seed=7 --test=perf ${2:+--$2} --shots="$1" --profile=test_shots ${QUALITY:+--quality=$QUALITY} --mute --exit-after=${EXIT:-75} </dev/null > "$L" 2>&1 &
G=$!
while kill -0 $G 2>/dev/null; do
  grep -qE 'SCRIPT ERROR|SHADER ERROR' "$L" && { sleep 1; kill $G 2>/dev/null; break; }
  grep -q '^LAST' "$L" && { for i in 1 2 3 4 5 6 7 8; do kill -0 $G 2>/dev/null || break; sleep 0.5; done; kill -0 $G 2>/dev/null && { echo 'IT WOULD NOT CLOSE'; kill -9 $G; }; break; }
  sleep 0.5
done
grep -E 'PERF|ERROR|at:' "$L" | awk '!seen[$0]++' | head -40
