#!/usr/bin/env sh
# i386 cdecl snapshot entry, run under qemu-i386 (host is x86_64).
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
SINTER=${SINTER:-$DIR/../../../../Sinter/build/install/sinter/sinter}

cd "$DIR" || exit 1
rm -rf build
SINTER_TARGET=i386-linux-musl SINTER_ZIG=${SINTER_ZIG:-zig} \
    "$SINTER" build -j2 > build.log 2>&1 || { tail -20 build.log; exit 1; }

BIN=$(find build -type f -perm -u+x | head -1)
[ -n "$BIN" ] || { echo "no binary"; exit 1; }
qemu-i386 -L /usr/i386-linux-gnu "$BIN" > "${TMPDIR:-/tmp}/sinterhook_snap_i386.got" 2>&1 || { cat "${TMPDIR:-/tmp}/sinterhook_snap_i386.got"; exit 1; }

diff -u expect.txt "${TMPDIR:-/tmp}/sinterhook_snap_i386.got" && echo "PASS sinterhook_snap_i386"
