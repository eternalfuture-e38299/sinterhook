#!/usr/bin/env sh
# Plan A: link the i386 entry asm with a pure C driver, no Sinter compiler.
set -eu
DIR=$(cd "$(dirname "$0")" && pwd)
BIN=${TMPDIR:-/tmp}/sinterhook_i386_driver
zig cc -target x86-linux-musl -O2 -o "$BIN" "$DIR/driver.c"
qemu-i386 "$BIN" > "${TMPDIR:-/tmp}/sinterhook_i386_driver.got"
diff -u "$DIR/expect.txt" "${TMPDIR:-/tmp}/sinterhook_i386_driver.got" && echo "PASS i386_driver"
