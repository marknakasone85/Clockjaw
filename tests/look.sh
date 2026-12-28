#!/bin/zsh
# Pictures of the forest without a game: tests/look.sh <folder> [name,name]. Stops at once if a script is broken.
cd "$(dirname "$0")/.."
mkdir -p "$1"
rm -f "$1/look.log"          # (an old one would look like this run had finished)
godot --path . --resolution 1600x900 --position ${POS:-40,40} res://tests/look.tscn -- --shots="$1" ${2:+--only=$2} --profile=test_look --mute --exit-after=${EXIT:-60} </dev/null > "$1/look.log" 2>&1 &
G=$!
while kill -0 $G 2>/dev/null; do
  grep -qE 'SCRIPT ERROR|SHADER ERROR' "$1/look.log" && { sleep 1; kill $G 2>/dev/null; break; }
  grep -q '^LAST' "$1/look.log" && { for i in 1 2 3 4 5 6 7 8; do kill -0 $G 2>/dev/null || break; sleep 0.5; done; kill -0 $G 2>/dev/null && { echo 'IT WOULD NOT CLOSE'; kill -9 $G; }; break; }
  sleep 0.5
done
grep -E 'SHOT|BUILD|ERROR|at:' "$1/look.log" | awk '!seen[$0]++' | head -40
