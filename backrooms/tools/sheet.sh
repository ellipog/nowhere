#!/bin/bash
# Puts four shots on one picture: sheet.sh out.png a.png b.png c.png d.png
set -eu
out=$1; shift
ffmpeg -v error -y -i "$1" -i "$2" -i "$3" -i "$4" -filter_complex "[0]format=rgb24,scale=960:-1:flags=area[a];[1]format=rgb24,scale=960:-1:flags=area[b];[2]format=rgb24,scale=960:-1:flags=area[c];[3]format=rgb24,scale=960:-1:flags=area[d];[a][b]hstack[x];[c][d]hstack[y];[x][y]vstack" -frames:v 1 "$out"
