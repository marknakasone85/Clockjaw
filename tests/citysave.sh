#!/bin/zsh
# Stop in the dead city and go on later: is everything still there?   tests/citysave.sh [seed]
cd "$(dirname "$0")/.."
s=${1:-7}
A="--profile=test_citysave$s --mute --test=citysave --exit-after=60"
one=$(godot --headless --fixed-fps 60 --path . -- --solo --seed=$s ${=A} --part=1 </dev/null 2>&1)
two=$(godot --headless --fixed-fps 60 --path . -- --continue ${=A} --part=2 </dev/null 2>&1)
print -r -- "$one\n$two" | grep -E '^(ok|FAILED|RESULT)|SCRIPT ERROR'
[[ "$(print -r -- "$one" | grep '^SAVED')" == "$(print -r -- "$two" | grep '^SAVED')" ]] && echo "exactly the same" || { echo "NOT THE SAME"; print -r -- "$one\n$two" | grep '^SAVED'; }
