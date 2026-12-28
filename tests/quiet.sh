#!/bin/zsh
# Waits until nobody's playing the built game on this Mac (tests with windows would get in the way). Looks every 5 seconds.
while pgrep -f "MacOS/(Clockjaw|Alarm Head The Forest)$" >/dev/null; do sleep 5; done
echo "nobody's playing now"
