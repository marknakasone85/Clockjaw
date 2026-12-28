#!/bin/zsh
# Plays the game by script and checks the rules, several tests at once (no window, no sound).
#   tests/run.sh                 all of them
#   tests/run.sh clockjaw build     just these
#   JOBS=10 tests/run.sh         more at a time (3 otherwise: other games are often being tested on this Mac too)
cd "$(dirname "$0")/.."
source tests/turn.sh
OUT="${TMPDIR:-/tmp}/clockjaw-tests"; mkdir -p "$OUT"
names=("$@"); (( $# )) || names=(caves deepfoes mine lever missions basics moved words clockjaw hide fakes build doors heights zip stranger tracks goals plane city zombies roofs rescue giant ways harpoon bunker closing upgrades beasts giants drive days book boss pal bridge deaths)
typeset -A long; long=(caves 400 deepfoes 400 mine 900 lever 700 doors 600 missions 500 deaths 280 bridge 300 boss 130 pal 130 heights 170 zip 420 tracks 130 goals 200 plane 600 city 700 zombies 500 roofs 400 rescue 700 giant 900)          # these play for longer (game time)
for t in $names; do
  turn
  rm -f "$HOME/Library/Application Support/Godot/app_userdata/Clockjaw/forest_test_$t.save"
  nice -n 5 godot --headless --fixed-fps 60 --path . -- --solo --no-foes --seed=${SEED:-7} --test=$t --profile=test_$t --port=25950 --mute --exit-after=${EXIT:-${long[$t]:-60}} </dev/null > "$OUT/$t.log" 2>&1 &
done
turn
(( $# )) || { godot --headless --path . --resolution 1600x900 res://tests/help.tscn -- --profile=test_help --mute </dev/null > "$OUT/help.log" 2>&1 & names+=(help); }          # (do the menu's pages fit on the screen?)
wait
bad=0
for t in $names; do
  echo "== $t"
  grep -E '^(ok|FAILED|RESULT)|SCRIPT ERROR|^ERROR|   at:|          at:' "$OUT/$t.log" | grep -vE '^ok|PagedAllocator|~Dependency|core/object/object.cpp|leaked at exit' | awk '!seen[$0]++' | head -${LINES_EACH:-14}
  grep -q "RESULT $t: .* 0 FAILED" "$OUT/$t.log" || bad=1
  grep -q "SCRIPT ERROR" "$OUT/$t.log" && bad=1
done
(( bad )) && echo "SOMETHING FAILED" || echo "ALL GOOD"
exit $bad
