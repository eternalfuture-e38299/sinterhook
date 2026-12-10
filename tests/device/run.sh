#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 eternalfuture-e38299
#
# Build the ELF resolver case for arm64-v8a, push it to /data/local/tmp and
# run it on the connected device.  This is a DEVICE_ARM64 smoke test.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SINTER_ROOT=$ROOT/../Sinter
SINTER=${SINTER:-$SINTER_ROOT/src/sinter/build/cmake/sinter}
PROJ=$HERE/sinterhook_resolve_elf_device
API=${API:-24}
ABI=${ABI:-arm64-v8a}

command -v adb >/dev/null 2>&1 || { echo "error: adb not found" >&2; exit 1; }

(cd "$PROJ" && SINTER_BIN="$SINTER" sh "$SINTER_ROOT/tools/android/build.sh" \
    --project "$PROJ" --abi "$ABI" --api "$API" --build)
bin="$PROJ/build/android/$ABI/build/sinterhook_resolve_elf_device"
[ -f "$bin" ] || { echo "error: artifact not found: $bin" >&2; exit 1; }

adb push "$bin" /data/local/tmp/sinterhook_resolve_elf_device >/dev/null
adb shell chmod 755 /data/local/tmp/sinterhook_resolve_elf_device
echo "== device =="
adb shell /data/local/tmp/sinterhook_resolve_elf_device
