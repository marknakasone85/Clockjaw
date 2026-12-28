#!/bin/zsh
# Pictures of the caves.  tests/caverns.sh <folder> [name,name]
cd "$(dirname "$0")/.."
mkdir -p "$1"
godot --path . --resolution ${RES:-1280x720} --position 40,40 res://tests/caverns.tscn -- --shots="$1" ${2:+--only=$2} --seed=${SEED:-7} --profile=test_caverns --mute --exit-after=80 </dev/null 2>&1 | grep -E 'BUILD|SHOT|ERROR|at:|LAST' | awk '!seen[$0]++' | head -40
