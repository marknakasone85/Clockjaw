#!/bin/zsh
# Opens a COPY of the forest somebody's really playing with this version, to see that it still works. The real one isn't touched.
cd "$(dirname "$0")/.."
U="$HOME/Library/Application Support/Godot/app_userdata"
D="$U/Clockjaw"; mkdir -p "$D"
F="$D/forest.save"; [[ -f "$F" ]] || F="$U/Alarm Head The Forest/forest.save"          # (nobody's started this version yet: the one it would bring along)
[[ -f "$F" ]] || { echo "There's no saved forest."; exit 0; }
cp "$F" "$D/forest_test_mine.save"
godot --headless --fixed-fps 60 --path . -- --continue --no-foes --test=opensave --profile=test_mine --port=25960 --mute --exit-after=60 </dev/null 2>&1 | grep -E '^(ok|FAILED|RESULT|FACT)|SCRIPT ERROR|at:.*res'
rm -f "$D/forest_test_mine.save"
