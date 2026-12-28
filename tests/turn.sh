#!/bin/zsh
# How many copies of the game run at once: other games are tested on this Mac too, so three, unless JOBS says otherwise.
# (`jobs | wc -l` always says 0 inside $( ), so that never held anything back.)
turn() { local -a r; while true; do r=(${(M)${(v)jobstates}:#running*}); (( $#r < ${JOBS:-${1:-3}} )) && return; sleep 0.3; done; }
