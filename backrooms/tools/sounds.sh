#!/bin/bash
# Cuts and mixes the pack's sounds from recordings downloaded from Freesound (all CC0, listed in pack/CREDITS.md).
#
# The recordings are in source/recordings/. tools/synth.calx makes what has no recording.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
work=$root/build/cut
room=$root/pack/assets/nowhere/sounds
src=$root/source/recordings
mkdir -p "$work" "$room"
ff() { ffmpeg -v error -y "$@"; }
sum() { awk "BEGIN { print $1 }"; }
ogg="-c:a libvorbis -q:a 5 -ar 44100 -map_metadata -1 -fflags +bitexact -flags:a +bitexact"
# The loops are long, quiet and dull, so they need far less.
loop="-c:a libvorbis -q:a 1 -map_metadata -1 -fflags +bitexact -flags:a +bitexact"

# ---- the hum of the lamps: four wide stretches, with 2 s at each end to fade over the next one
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
   "[0][2]amix=inputs=2:normalize=0[l];[1][3]amix=inputs=2:normalize=0[r];[l][r]join=inputs=2:channel_layout=stereo" "$work/hum.wav"
for n in 1 2 3 4; do
    ff -ss $((n * 14 - 12)) -t 10 -i "$work/hum.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=8:d=2:curve=qsin" $loop -ar 24000 "$room/hum$n.ogg"
done

# ---- a lamp that's going: hum with pops
strip "$src/871465_9839964.mp3" 3 14 "highpass=f=90,equalizer=f=3000:t=o:w=2:g=-8,lowpass=f=3200,aecho=0.8:0.5:23|41|67:0.35|0.25|0.15" -28 "$work/e.wav"
ff -i "$work/e.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=12:d=2:curve=qsin" -t 14 -ac 1 $loop -ar 16000 "$room/buzz.ogg"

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
ff -i "$work/t.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=22:d=2:curve=qsin" -ac 2 $loop -ar 16000 "$room/tape.ogg"

# ---- what stands in there, near
(cd "$root" && calx run --release tools/synth.calx)
(cd "$root" && calx run --release tools/scuttle.calx)
for n in scuttle1 scuttle2 scuttle3 draw_breath clench slam1 slam2 slam3 lash; do
    ff -i "$work/$n.wav" -af "highpass=f=36,aecho=0.8:0.65:28|59|101:0.26|0.15|0.09" $ogg "$room/$n.ogg"
done
near() { # recording, from, how long, filter, how loud its loudest is, how long it fades at its end, out
    ff -ss "$2" -t "$3" -i "$1" -af "aformat=channel_layouts=mono,$4" -ar 44100 "$work/near.wav"
    ff -i "$work/near.wav" -af "volume=$(sum "$5 - ($(peak "$work/near.wav"))")dB,afade=t=in:d=0.003,afade=t=out:st=$(sum "$3 - $6"):d=$6" -ac 1 $ogg "$room/$7.ogg"
}
near "$src/740545_5287430.mp3" 0.997 0.18 "highpass=f=180" -4 0.08 tick1
near "$src/740545_5287430.mp3" 1.997 0.18 "highpass=f=180" -4 0.08 tick2
near "$src/740545_5287430.mp3" 2.998 0.18 "highpass=f=180" -4 0.08 tick3
near "$src/345805_191884.mp3" 0.42 3.05 "highpass=f=200,aecho=0.8:0.5:31|53|89:0.22|0.16|0.10" -4 0.35 ring
near "$src/509171_10957758.mp3" 0 5.7 "highpass=f=120" -4 0.2 typing
near "$src/410740_7118067.mp3" 44.1 6.3 "highpass=f=140,afftdn=nr=12,lowpass=f=9000" -4 0.6 copy
near "$work/glug.wav" 0 2.4 "lowpass=f=2600,aecho=0.8:0.4:19|37:0.3|0.15" -5 0.5 glug
going() { # recording, from, filter, mean level, rate, out: 12 s that fade over the next 12 s
    strip "$1" "$2" 12 "$3" "$4" "$work/going.wav"
    ff -i "$work/going.wav" -af "afade=t=in:d=2:curve=qsin,afade=t=out:st=10:d=2:curve=qsin" -ac 1 $loop -ar "$5" "$room/$6.ogg"
}
going "$src/730438_12863902.mp3" 4 "highpass=f=45,lowpass=f=5000" -24 16000 cold
going "$work/fan.wav" 0 "highpass=f=90" -27 16000 fan

# ---- steps where the water stands, and drops
n=1
for at in 1.28 4.30 7.55 8.40; do
    near "$src/369579_4800355.mp3" "$at" 0.48 "highpass=f=260,lowpass=f=5200,aecho=0.8:0.5:43|71:0.25|0.15" -7 0.25 "wade$n"
    n=$((n + 1))
done
for n in 1 2 3 4; do
    ff -i "$work/drip$n.wav" -af "apad=pad_dur=1.9,aecho=0.8:0.7:43|71|113|173|251|367:0.34|0.30|0.24|0.18|0.12|0.07" -ar 44100 "$work/wet.wav"
    ff -i "$work/wet.wav" -af "volume=$(sum "-5 - ($(peak "$work/wet.wav"))")dB,afade=t=out:st=1.1:d=1.2" -t 2.3 -ac 1 $ogg "$room/drip$n.ogg"
done

# ---- all lamps go out, and on again: a breaker far off, and the tubes
mix() { # breaker, how loud, tubes, how loud, how long, out
    ff -i "$1" -i "$3" -filter_complex \
       "[0]volume=$(sum "$2 - ($(peak "$1"))")dB[a];[1]volume=$(sum "$4 - ($(peak "$3"))")dB[b];[a][b]amix=inputs=2:normalize=0:duration=longest,apad=pad_dur=2,$echoes,alimiter=limit=0.8,afade=t=out:st=$(sum "$5 - 1.5"):d=1.5" \
       -t "$5" -ac 1 $ogg "$room/$6.ogg"
}
ff -ss 0.18 -t 2.1 -i "$src/131599_823769.mp3" -af "aformat=channel_layouts=mono,highpass=f=35,lowpass=f=3200" -ar 44100 "$work/b1.wav"
ff -ss 0.05 -t 1.3 -i "$src/451933_612689.mp3" -af "aformat=channel_layouts=mono,highpass=f=35,lowpass=f=2600" -ar 44100 "$work/b2.wav"
mix "$work/b1.wav" -4 "$work/out.wav" -9 5 out
ff -ss 0.48 -t 4.3 -i "$src/574100_97550.mp3" -af "aformat=channel_layouts=mono,highpass=f=70,lowpass=f=8000" -ar 44100 "$work/tubes.wav"
ff -i "$work/tubes.wav" -i "$work/on.wav" -filter_complex "[0]volume=$(sum "-3 - ($(peak "$work/tubes.wav"))")dB[a];[1]volume=$(sum "-8 - ($(peak "$work/on.wav"))")dB[b];[a][b]amix=inputs=2:normalize=0:duration=longest" "$work/lit.wav"
mix "$work/b2.wav" -11 "$work/lit.wav" -4 5.5 on
# ---- what someone puts a hand on
small="aecho=0.8:0.5:29|47|83:0.20|0.14|0.09"
near "$work/tone.wav" 0 3.3 "highpass=f=260,lowpass=f=4200" -9 0.2 tone
near "$work/line.wav" 0 8.4 "highpass=f=280,lowpass=f=3800" -7 0.2 line
near "$work/bell.wav" 0 3.1 "highpass=f=400,$small" -6 0.8 bell
near "$work/can.wav" 0 3.2 "highpass=f=45,$small" -4 0.5 can
near "$work/locked.wav" 0 1.3 "highpass=f=70,$small" -4 0.4 locked
near "$work/inside.wav" 0 1.6 "highpass=f=60,lowpass=f=950,$small" -5 0.4 inside
near "$work/valve.wav" 0 2.0 "highpass=f=350,lowpass=f=7500,$small" -10 0.2 valve
near "$work/drum.wav" 0 1.7 "highpass=f=45,$small" -4 0.6 drum
near "$work/click.wav" 0 0.25 "highpass=f=150" -9 0.1 click
near "$work/tap.wav" 0 3.5 "highpass=f=160,$small" -11 0.3 tap

# ---- windows, heaters and torn cables
near "$work/glass.wav" 0 0.8 "highpass=f=70,$small" -6 0.3 glass
near "$work/knocking.wav" 0 2.4 "highpass=f=60,lowpass=f=2100,$small" -5 0.6 knocking
near "$work/heat.wav" 0 3.3 "highpass=f=90,$small" -13 0.6 heat
near "$work/spark.wav" 0 1.0 "highpass=f=120,$small" -7 0.2 spark
going "$work/wind.wav" 0 "highpass=f=110,lowpass=f=2400" -31 16000 wind

# ---- the lifts, whose car is small and made of wood, and the fans
near "$work/lift_ding.wav" 0 2.4 "highpass=f=200,$small" -6 1.0 lift_ding
near "$work/lift_doors.wav" 0 2.3 "highpass=f=40,$small" -5 0.4 lift_doors
near "$work/lift_comes.wav" 0 4.2 "highpass=f=38,lowpass=f=4000,$small" -9 0.5 lift_comes
near "$work/drawer.wav" 0 1.4 "highpass=f=70,lowpass=f=9000,$small" -8 0.3 drawer
going "$work/lift_way.wav" 0 "highpass=f=32,lowpass=f=3600" -22 16000 lift_way
ff -i "$work/lift_music.wav" -af "highpass=f=380,highpass=f=300,lowpass=f=3100,acrusher=bits=9:mix=0.35,$small" -ar 44100 "$work/speaker.wav"
ff -i "$work/speaker.wav" -af "volume=$(sum "-7 - ($(peak "$work/speaker.wav"))")dB,afade=t=in:d=0.6,afade=t=out:st=19.5:d=2.0" -t 21.5 -ac 1 $loop -ar 16000 "$room/lift_music.ogg"
going "$work/blades.wav" 0 "highpass=f=38,lowpass=f=2600" -29 16000 blades

# ---- the tall clock, the boiler and the pipes
near "$work/tock1.wav" 0 0.33 "highpass=f=70,$small" -6 0.12 tock1
near "$work/tock2.wav" 0 0.33 "highpass=f=70,$small" -6 0.12 tock2
near "$work/gong.wav" 0 6.4 "highpass=f=90,$small" -5 2.0 gong
near "$work/steam.wav" 0 3.2 "highpass=f=900" -12 0.3 steam
going "$work/fire.wav" 0 "highpass=f=32,lowpass=f=6500" -25 16000 fire
far "$work/pipe1.wav" 0 3.5 "highpass=f=90,lowpass=f=3200" pipe1
far "$work/pipe2.wav" 0 3.5 "highpass=f=80,lowpass=f=2400" pipe2

# ---- somewhere in the ward and in the hotel, with walls in between
far "$work/beats.wav" 0 12.8 "highpass=f=200,lowpass=f=1500" beats
ff -i "$work/band.wav" -af "highpass=f=85,lowpass=f=640,lowpass=f=1100,apad=pad_dur=1.6,$echoes" -ar 44100 "$work/wall.wav"
ff -i "$work/wall.wav" -af "volume=$(sum "-4 - ($(peak "$work/wall.wav"))")dB,afade=t=in:d=3,afade=t=out:st=43:d=4.5" -t 47.5 -ac 1 $loop -ar 16000 "$room/band.ogg"
ls -la "$room"
