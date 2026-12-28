#!/bin/zsh
# Every creature, six to a sheet: tests/zoo.sh <folder> [0,1,2]. Stops at once if a script is broken.
cd "$(dirname "$0")/.."
mkdir -p "$1"
rm -f "$1/zoo.log"          # (an old one would look like this run had finished)
godot --path . --resolution ${RES:-1600x900} --position ${POS:-40,40} res://tests/zoo.tscn -- --shots="$1" ${2:+--only=$2} ${QUALITY:+--quality=$QUALITY} --profile=test_zoo --mute --exit-after=${EXIT:-60} </dev/null > "$1/zoo.log" 2>&1 &
G=$!
while kill -0 $G 2>/dev/null; do
  grep -qE 'SCRIPT ERROR|SHADER ERROR' "$1/zoo.log" && { sleep 1; kill $G 2>/dev/null; break; }
  grep -q '^LAST' "$1/zoo.log" && { for i in 1 2 3 4 5 6 7 8; do kill -0 $G 2>/dev/null || break; sleep 0.5; done; kill -0 $G 2>/dev/null && { echo 'IT WOULD NOT CLOSE'; kill -9 $G; }; break; }
  sleep 0.5
done
grep -E 'SHOT|BUILD|ERROR|at:' "$1/zoo.log" | awk '!seen[$0]++' | head -40
