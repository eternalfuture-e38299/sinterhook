#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 eternalfuture-e38299
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SINTER_ROOT=$ROOT/../Sinter
SINTER=${SINTER:-$SINTER_ROOT/build/install/sinter/sinter}
PROJ=$HERE/sinterhook_inline_plt_device
API=${API:-24}
ABI=${ABI:-arm64-v8a}
adb devices | grep -q "$ABI\|device" || true
(cd "$PROJ" && SINTER_BIN="$SINTER" sh "$SINTER_ROOT/tools/android/build.sh" \
    --project "$PROJ" --abi "$ABI" --api "$API" --build)
bin="$PROJ/build/android/$ABI/build/sinterhook_inline_plt_device"
[ -f "$bin" ] || { echo "error: artifact not found: $bin" >&2; exit 1; }
adb push "$bin" /data/local/tmp/sinterhook_inline_plt_device >/dev/null
adb shell chmod 755 /data/local/tmp/sinterhook_inline_plt_device
echo "== device =="
adb shell /data/local/tmp/sinterhook_inline_plt_device
