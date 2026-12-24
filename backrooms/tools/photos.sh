#!/bin/bash
# Takes the photographs that lie about in the level, with the viewer, and prints them for tools/paper.calx's fonts.
#
#   bash tools/photos.sh
set -eu
cd "$(dirname "$0")/.."
shot() {
  calx run --release tools/view.calx -- at $2 $3 > /dev/null
  cp shots/view-at.png "shots/photo_$1.png"
}
shot 0 "47.6 64 43.0 180 2" "time=33 figure=53.6,29.2,0"
shot 1 "47.6 64 43.0 180 2" "time=33 figure=44.4,36.2,20"
shot 1b "47.6 64 43.0 180 2" "time=33 figure=51.0,35.2,-20"
shot 2 "22.0 64 40.2 180 3" "time=33 lift=open dark=1"
shot 3 "90.5 64 175.2 -86 1" "time=33"
shot 4 "187.6 64 -8.3 -113 18" "time=33"
shot 5 "88.5 64 -263.5 -14 1" "time=33 dark=1 figure=89.6,-258.5,180"
calx run --release tools/polaroid.calx
