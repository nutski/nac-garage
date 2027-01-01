#!/bin/bash
# build.sh [pc|nac]... - compiles the reader and its four small helpers, for songs, for the last known values, for the height and for the massage screens: for this PC (tests with logs) and for the NAC (static, no libraries needed)
set -e
cd "$(dirname "$0")/.."
zig=${ZIG:-zig}          # zig 0.14.1
flags="-std=gnu11 -O2 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function"
for what in ${*:-pc nac}; do
    case $what in
        pc)  "$zig" cc $flags -DPC_TEST -o tests/garaged.exe reader/garaged.c
             "$zig" cc $flags -DPC_TEST -o tests/garage-song.exe reader/song.c -lws2_32
             "$zig" cc $flags -DPC_TEST -o tests/garage-ask.exe reader/ask.c -lws2_32
             "$zig" cc $flags -DPC_TEST -o tests/garage-height.exe reader/height.c -lws2_32 ;;
        nac) "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garaged reader/garaged.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garage-song reader/song.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garage-ask reader/ask.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garage-height reader/height.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o tools/garage-look reader/look.c            # these two are not in car: they are not installed
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o tools/garage-coding reader/coding.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garage-seat reader/seat.c
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garage-coding reader/coding.c     # helper.sh, for the tab Car Config
             "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o tools/garage-keys reader/keys.c ;;                  # not installed either
    esac
done
ls -la tests/garaged.exe tests/garage-song.exe tests/garage-ask.exe tests/garage-height.exe car/bin/* 2>/dev/null | awk '{print $5, $9}'
