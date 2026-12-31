#!/bin/bash
# build.sh - compiles the helper of mod 29 for the NAC, and puts the mod together in 29_AA_Corner.
set -e
cd "$(dirname "$0")"
zig=${ZIG:-zig}          # zig 0.14.1
to=29_AA_Corner
flags="-std=gnu11 -O2 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function"
"$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o src/nacu29-corner src/corner.c
mkdir -p "$to/payload"
cp src/nacu29-corner src/Corner.qml src/block.qml src/common.sh src/feature-apply.sh src/config src/nacu29-corner.service "$to/payload/"
cp src/install.sh src/uninstall.sh src/check-clean.sh src/about.txt "$to/"
(cd "$to/payload" && rm -f payload.md5 && md5sum -b * | sed 's/ \*/  /' | grep -v '  config$' >payload.md5)
ls -la "$to" "$to/payload" | awk 'NF > 8 {print $5, $9}'
