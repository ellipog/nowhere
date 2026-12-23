#!/bin/bash
# Takes the title screen's six pictures in the running client. The lamps don't glow in them, as the glow would end at their edges.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
glow=$root/pack/assets/backrooms/shaders/post/glow.fsh
out=$root/pack/assets/minecraft/textures/gui/title/background
keep=$root/build/glow.fsh
mkdir -p "$out" "$root/build" "$root/shots"
cp "$glow" "$keep"
sed -i 's|^    fragColor.r = lamp.*|&\n    fragColor = vec4(texelFetch(InSampler, ivec2(gl_FragCoord.xy), 0).rgb, 1.0);|' "$glow"
{
  echo "slot 1"
  echo reload
  echo "hud off"
  echo "fov 90"
  i=0
  for a in "0 0" "90 0" "180 0" "-90 0" "0 -90" "0 90"; do
    echo "tp @s $1 $a"
    echo "wait 12"
    echo chunks
    echo "shot shots/pano$i.png"
    i=$((i + 1))
  done
  echo "fov 70"
  echo "slot 0"
} > "$root/rig/in/pano.txt.part"
mv "$root/rig/in/pano.txt.part" "$root/rig/in/pano.txt"
for _ in $(seq 1 120); do
  if [ -f "$root/rig/in/pano.txt.done" ]; then break; fi
  sleep 0.5
done
cp "$keep" "$glow"
for i in 0 1 2 3 4 5; do
  ffmpeg -v error -y -i "$root/shots/pano$i.png" -vf "crop=ih:ih,scale=1024:1024:flags=lanczos" "$out/panorama_$i.png"
done
