#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 eternalfuture-e38299
#
# Cross-build the Mach-O resolver case.  Running it needs a macOS guest
# (QEMU + OpenCore) which is not available in this workspace: the report
# must say 未运行, never 通过.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SINTER=${SINTER:-$ROOT/../Sinter/src/sinter/build/cmake/sinter}
PROJ=$HERE/sinterhook_resolve_macho_qemu
TARGET=${TARGET:-x86_64-macos-none}

[ -x "$SINTER" ] || { echo "error: sinter not found: $SINTER" >&2; exit 1; }
cd "$PROJ"
SINTER_TARGET="$TARGET" SINTER_ZIG="${SINTER_ZIG:-zig}" "$SINTER" build -j 4
echo "cross-built $TARGET (not executed)"
