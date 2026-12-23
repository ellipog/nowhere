#!/bin/bash
# Reloads the pack in the running client and takes the shots listed in tools/views.txt.
#
#   look.sh <prefix> [view ...]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
prefix=$1
shift
mkdir -p "$root/rig/in" "$root/shots"
script=$root/rig/in/$(date +%s)-$prefix.txt
{
  echo world
  if [ "${RELOAD:-1}" = 1 ]; then echo reload; fi
  echo "hud ${HUD:-off}"
  while read -r name x y z yaw pitch; do
    [ $# -gt 0 ] && [[ " $* " != *" $name "* ]] && continue
    echo "tp @s $x $y $z $yaw $pitch"
    echo "wait ${WAIT:-12}"
    echo "chunks"
    echo "shot shots/$prefix-$name.png"
  done < "$root/tools/views.txt"
} > "$script.part"
mv "$script.part" "$script"
for _ in $(seq 1 400); do
  [ -f "$script.done" ] && exit 0
  sleep 0.5
done
echo "the client didn't finish"
exit 1
