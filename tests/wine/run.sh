#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 eternalfuture-e38299
#
# Build the PE resolver case for Windows and run it under Wine.
# This is a Wine-host smoke test, not a Windows verification.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SINTER=${SINTER:-$ROOT/../Sinter/src/sinter/build/cmake/sinter}
PROJ=$HERE/sinterhook_resolve_pe_wine
TARGET=${TARGET:-x86_64-windows-gnu}
ZIG=${SINTER_ZIG:-zig}

[ -x "$SINTER" ] || { echo "error: sinter not found: $SINTER" >&2; exit 1; }
command -v wine >/dev/null 2>&1 || { echo "error: wine not found" >&2; exit 1; }

cd "$PROJ"
SINTER_TARGET="$TARGET" SINTER_ZIG="$ZIG" "$SINTER" build -j 4
exe=$(ls -1 build/cmake/*.exe 2>/dev/null | head -n 1)
[ -n "$exe" ] || { echo "error: no .exe produced" >&2; exit 1; }

echo "== Wine ($TARGET) =="
WINEDEBUG=-all wine "$exe"
