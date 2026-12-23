#!/usr/bin/env bash
# Stops this folder's test clients, if any are running, and says when they're gone.
set -eu
run=$(cd "$(dirname "$0")" && pwd)/run
for pid in $(ps -eo pid,args | grep '[K]notClient' | awk '{print $1}'); do
  if [ "$(readlink "/proc/$pid/cwd")" = "$run" ]; then
    kill "$pid"
    timeout 30 tail --pid="$pid" -f /dev/null
  fi
done
