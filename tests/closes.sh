#!/bin/zsh
# Opens the built Mac app in a real window and closes it, five times: does it always close, and how long does it take?
# HANG=1 tests/closes.sh 1: it freezes on purpose, and settings._make_sure has to end it after 8 seconds.
cd "$(dirname "$0")/.."
APP="${BUILD_DIR:-builds}/Clockjaw.app/Contents/MacOS/Clockjaw"
L="${TMPDIR:-/tmp}/clockjaw-close.log"
for i in {1..${1:-5}}; do
  rm -f "$L"
  "$APP" --resolution 1280x720 --position 40,40 -- --solo --start=7 --probe --shots=/tmp --profile=test_close --port=25999 --mute --exit-after=3 ${HANG:+--hang} </dev/null > "$L" 2>&1 & G=$!
  S=$(date +%s)
  for k in {1..450}; do sleep 0.1; grep -q '^BYE' "$L" 2>/dev/null && break; kill -0 $G 2>/dev/null || break; done          # (the first start of a new build makes its shaders: slow on a busy Mac)
  echo "run $i was ready to close after $(( $(date +%s) - S )) s"; grep -q '^BYE' "$L" || { echo "run $i never got as far as closing ($(( $(date +%s) - S )) s)"; kill -9 $G 2>/dev/null; continue; }
  T=$(date +%s%N 2>/dev/null); n=0
  while kill -0 $G 2>/dev/null && (( n < 110 )); do sleep 0.1; n=$((n+1)); done
  if kill -0 $G 2>/dev/null; then echo "run $i FROZE while closing"; sample $G 1 -file "${TMPDIR:-/tmp}/clockjaw-froze.txt" >/dev/null 2>&1; kill -9 $G; else echo "run $i closed in $((n / 10.0)) s"; fi
done
