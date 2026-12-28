#!/bin/zsh
# Is every script fine? (a few seconds)
cd "$(dirname "$0")/.."
godot --headless --path . res://tests/check.tscn -- --profile=test_check --port=25999 --mute --exit-after=40 </dev/null 2>&1 | grep -E 'Parse Error|Compile Error|at: GDScript|BROKEN|CHECK' | awk '!seen[$0]++' | head -${1:-40}
