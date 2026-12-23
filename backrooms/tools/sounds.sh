#!/bin/bash
# Cuts and mixes the packs' sounds from recordings downloaded from Freesound (all CC0, listed in CREDITS.md).
#
# The recordings are in source/recordings/.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
work=$root/build/cut
room=$root/pack/assets/backrooms/sounds
tape=$root/camcorder/assets/camcorder/sounds
src=$root/source/recordings
mkdir -p "$work" "$room" "$tape"
ff() { ffmpeg -v error -y "$@"; }
sum() { awk "BEGIN { print $1 }"; }
ogg="-c:a libvorbis -q:a 5 -ar 44100 -map_metadata -1"

# ---- the hum of the lamps: a long wide loop, with 2 s at each end to fade over the next one
level() { ffmpeg -hide_banner -i "$1" -af volumedetect -f null - 2>&1 | grep -o 'mean_volume: [-0-9.]*' | cut -d' ' -f2; }
strip() { # recording, from, how long, filter, mean level wanted, out
    ff -ss "$2" -t "$3" -i "$1" -af "aformat=channel_layouts=mono,$4" -ar 44100 "$work/strip.wav"
    ff -i "$work/strip.wav" -af "volume=$(sum "$5 - ($(level "$work/strip.wav"))")dB" "$6"
}
strip "$src/273625_152878.mp3" 20 64 "highpass=f=50,lowpass=f=9000" -32 "$work/a.wav"
strip "$src/273625_152878.mp3" 130 64 "highpass=f=50,lowpass=f=9000" -32 "$work/b.wav"
strip "$src/454098_612689.mp3" 3 64 "highpass=f=90,lowpass=f=8000" -41 "$work/c.wav"
strip "$src/454098_612689.mp3" 15 64 "highpass=f=90,lowpass=f=8000" -41 "$work/d.wav"
ff -i "$work/a.wav" -i "$work/b.wav" -i "$work/c.wav" -i "$work/d.wav" -filter_complex \
   "[0][2]amix=inputs=2:normalize=0[l];[1][3]amix=inputs=2:normalize=0[r];[l][r]join=inputs=2:channel_layout=stereo,afade=t=in:d=4:curve=qsin,afade=t=out:st=60:d=4:curve=qsin" \
   $ogg "$room/hum.ogg"

# ---- a lamp that's going: hum with pops
strip "$src/871465_9839964.mp3" 3 14 "highpass=f=90,equalizer=f=3000:t=o:w=2:g=-8,lowpass=f=3200,aecho=0.8:0.5:23|41|67:0.35|0.25|0.15" -28 "$work/e.wav"
ff -i "$work/e.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=12:d=2:curve=qsin" -t 14 -ac 1 $ogg "$room/buzz.ogg"

# ---- steps on carpet, a little damp
peak() { ffmpeg -hide_banner -i "$1" -af volumedetect -f null - 2>&1 | grep -o 'max_volume: [-0-9.]*' | cut -d' ' -f2; }
n=1
wet=(4.35 7.60 8.44 8.95 1.32 10.28)
for at in 9.535 10.350 22.440 23.135 23.962 30.958; do
    ff -ss "$at" -t 0.26 -i "$src/435691_3922633.mp3" -af "aformat=channel_layouts=mono,highpass=f=55,equalizer=f=1800:t=o:w=1.2:g=-5,lowpass=f=2100,afade=t=in:d=0.006,afade=t=out:st=0.10:d=0.18" -ar 44100 "$work/dry.wav"
    ff -ss "${wet[$((n - 1))]}" -t 0.26 -i "$src/369579_4800355.mp3" -af "aformat=channel_layouts=mono,highpass=f=250,lowpass=f=2600,afade=t=in:d=0.02,afade=t=out:st=0.10:d=0.18" -ar 44100 "$work/wet.wav"
    ff -i "$work/dry.wav" -i "$work/wet.wav" -filter_complex \
       "[0]volume=$(sum "-3 - ($(peak "$work/dry.wav"))")dB[d];[1]volume=$(sum "-14 - ($(peak "$work/wet.wav"))")dB[w];[d][w]amix=inputs=2:normalize=0,alimiter=limit=0.8" \
       -ac 1 $ogg "$room/step$n.ogg"
    n=$((n + 1))
done

# ---- somewhere else in there: a door, two knocks and something heavy
echoes="aecho=0.8:0.75:61|97|149|211|307|433|601:0.5|0.44|0.36|0.29|0.21|0.14|0.08"
far() { # recording, from, how long, filter, out
    ff -ss "$2" -t "$3" -i "$1" -af "aformat=channel_layouts=mono,$4,afade=t=in:d=0.01,apad=pad_dur=1.6,$echoes" -ar 44100 "$work/far.wav"
    ff -i "$work/far.wav" -af "volume=$(sum "-3 - ($(peak "$work/far.wav"))")dB,afade=t=out:st=$(sum "$3 + 0.9"):d=1.2" -ac 1 $ogg "$room/$5.ogg"
}
far "$src/478076_4965320.mp3" 0.80 3.1 "highpass=f=45,lowpass=f=1300" door
far "$src/186517_167260.mp3" 2.79 1.35 "highpass=f=60,lowpass=f=500" knock1
far "$src/186517_167260.mp3" 10.64 0.95 "highpass=f=60,lowpass=f=450" knock2
far "$src/653294_9808878.mp3" 0 5.5 "highpass=f=35,lowpass=f=320" heavy
far "$src/457742_4574070.mp3" 0.25 2.1 "highpass=f=35,lowpass=f=600" thud

# ---- the camcorder's motor
strip "$src/447887_1637116.mp3" 48.5 24 "highpass=f=180,lowpass=f=4200" -53 "$work/t.wav"
ff -i "$work/t.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=22:d=2:curve=qsin" -ac 2 $ogg "$tape/tape.ogg"
# its mechanism as it starts, and as it stops
ff -ss 44.55 -t 1.55 -i "$src/447887_1637116.mp3" -af "aformat=channel_layouts=mono,highpass=f=180,afade=t=in:d=0.02,afade=t=out:st=1.45:d=0.1" -ar 44100 "$work/up.wav"
ff -i "$work/up.wav" -af "volume=$(sum "-21 - ($(peak "$work/up.wav"))")dB" -ac 2 $ogg "$tape/up.ogg"
ff -ss 77.45 -t 0.95 -i "$src/447887_1637116.mp3" -af "aformat=channel_layouts=mono,highpass=f=180,afade=t=in:d=0.15,afade=t=out:st=0.87:d=0.08" -ar 44100 "$work/down.wav"
ff -i "$work/down.wav" -af "volume=$(sum "-25 - ($(peak "$work/down.wav"))")dB" -ac 2 $ogg "$tape/down.ogg"
ls -la "$room" "$tape"
