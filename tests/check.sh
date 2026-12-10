#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 eternalfuture-e38299
#
# SinterHook's own gate.  It never calls Sinter/tests/check.sh and its
# pass/fail count is independent of the Sinter baseline.
#
#   sh tests/check.sh [sinter-binary]
#
# Cases live under tests/cases/<name> and are judged by the files beside the
# sources: expect.txt, expect_run_error.txt, expect_error.txt, expect_warn.txt,
# assert_gen.txt.  Wine / QEMU / device suites have their own run.sh.
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
SINTER=${1:-${SINTER:-}}
if [ -z "$SINTER" ]; then
    for c in "$ROOT/../Sinter/build/install/sinter/sinter" \
             "$ROOT/../Sinter/src/sinter/build/cmake/sinter"; do
        if [ -x "$c" ]; then SINTER=$c; break; fi
    done
fi
[ -n "$SINTER" ] && [ -x "$SINTER" ] || {
    echo "error: sinter binary not found; pass it as the first argument or set SINTER" >&2
    exit 1
}
case "$SINTER" in /*) ;; *) SINTER=$(cd "$(dirname "$SINTER")" && pwd)/$(basename "$SINTER") ;; esac

WORK=${SINTERHOOK_TEST_WORK:-${TMPDIR:-/tmp}/sinterhook_tests_$$}
rm -rf "$WORK"
mkdir -p "$WORK"
# Preserve the repository layout so `path:../../..` (the hook package) and
# `../Sinter/packages/std` (read-only std dependency) resolve as they do here.
cp -r "$ROOT" "$WORK/sinterhook"
rm -rf "$WORK/sinterhook/tests/cases"/*/build
ln -s "$ROOT/../Sinter" "$WORK/Sinter"

pass=0
fail=0
note() { printf '%s %s\n' "$1" "$2"; }

check_gen() {
    gen="$1/gen_all.c"
    : > "$gen"
    find "$1/build" -type f -name '*.c' -path '*gen*' 2>/dev/null | sort > "$1/gen_list.txt"
    while IFS= read -r f; do cat "$f" >> "$gen"; done < "$1/gen_list.txt"
    find "$1/build" -type f -name 'CMakeLists.txt' 2>/dev/null | sort > "$1/cfg_list.txt"
    while IFS= read -r f; do cat "$f" >> "$gen"; done < "$1/cfg_list.txt"
    bad=""
    while IFS= read -r line; do
        case "$line" in ''|'#'*) continue ;; esac
        op=${line%%|*}
        pat=${line#*|}
        want=${op#??}
        n=$(grep -oF -- "$pat" "$gen" 2>/dev/null | wc -l | tr -d ' ')
        ok=1
        case "$op" in
            '<='*) [ "$n" -le "$want" ] || ok=0 ;;
            '>='*) [ "$n" -ge "$want" ] || ok=0 ;;
            '=='*) [ "$n" -eq "$want" ] || ok=0 ;;
            *) ok=0 ;;
        esac
        [ "$ok" -eq 1 ] || bad="$bad [$op 期望$want 实得$n :: $pat]"
    done < "$2"
    [ -z "$bad" ] && return 0
    printf '%s\n' "$bad"
    return 1
}

# SinterHook owns the generated-C dialect.  We check it with -pedantic
# (warnings stay warnings), not -pedantic-errors: the function-value casts in
# this project are written to stay legal ISO C, but the compiler front-end is
# not ours to change.
check_pedantic() {
    cc=${CC:-gcc}
    command -v "$cc" >/dev/null 2>&1 || return 0
    incs=""
    for incd in $(find "$1" -type d -name include 2>/dev/null); do incs="$incs -I $incd"; done
    bad=""
    find "$1/build" -type f -name '*.c' -path '*gen*' 2>/dev/null | sort > "$1/ped_list.txt"
    while IFS= read -r f; do
        out=$("$cc" -std=c17 -pedantic -fsyntax-only "$f" -I "$(dirname "$f")" $incs 2>&1 |
              grep -F 'error:' | head -3)
        [ -z "$out" ] || bad="$bad
  $out"
    done < "$1/ped_list.txt"
    [ -z "$bad" ] && return 0
    printf '%s\n' "$bad"
    return 1
}

run_case() {
    src="$1"
    cname=$(basename "$src")
    dir="$WORK/sinterhook/tests/cases/$cname"
    log="$WORK/$cname.log"
    out="$WORK/results/$cname"
    if [ -f "$dir/prebuild.sh" ]; then
        ( cd "$dir" && SINTER="$SINTER" sh ./prebuild.sh ) >>"$log" 2>&1 || {
            printf 'FAIL %s\n' "$cname: prebuild.sh 失败（$log）" > "$out"; return 0; }
    fi
    if [ -f "$src/expect_error.txt" ]; then
        if ( cd "$dir" && "$SINTER" build -j "${SINTER_JOBS:-2}" ) >"$log" 2>&1; then
            printf 'FAIL %s\n' "$cname: 应当被拒绝却构建成功" > "$out"; return 0
        fi
        bad=""
        while IFS= read -r n; do [ -n "$n" ] && { grep -qF -- "$n" "$log" || bad="$bad [$n]"; }; done < "$src/expect_error.txt"
        if [ -z "$bad" ]; then printf 'PASS %s\n' "$cname (反向：诊断命中)" > "$out"; else printf 'FAIL %s\n' "$cname: 诊断缺少 $bad" > "$out"; fi
        return 0
    fi
    if [ -f "$src/expect_run_error.txt" ]; then
        if ( cd "$dir" && "$SINTER" build --run -j "${SINTER_JOBS:-2}" ) >"$log" 2>&1; then
            printf 'FAIL %s\n' "$cname: 应当运行期被拒绝却成功" > "$out"; return 0
        fi
        bad=""
        while IFS= read -r n; do [ -n "$n" ] && { grep -qF -- "$n" "$log" || bad="$bad [$n]"; }; done < "$src/expect_run_error.txt"
        if [ -z "$bad" ]; then printf 'PASS %s\n' "$cname (反向：运行期诊断命中)" > "$out"; else printf 'FAIL %s\n' "$cname: 诊断缺少 $bad" > "$out"; fi
        return 0
    fi
    if ! ( cd "$dir" && "$SINTER" build --run -j "${SINTER_JOBS:-2}" ) >"$log" 2>&1; then
        printf 'FAIL %s\n' "$cname: 构建或运行失败（$log）" > "$out"; return 0
    fi
    if ! pedbad=$(check_pedantic "$dir"); then
        printf 'FAIL %s\n' "$cname: 生成的 C 有 error$pedbad" > "$out"; return 0
    fi
    got="$dir/got.txt"
    tr -d '\000' < "$log" | sed -n '/^----  *[^ ]*  *----$/,$p' | sed '1d' > "$got"
    if ! diff -u "$src/expect.txt" "$got" > "$dir/diff.txt" 2>&1; then
        printf 'FAIL %s\n' "$cname: 输出与 expect.txt 不一致（$dir/diff.txt）" > "$out"; return 0
    fi
    if [ -f "$src/expect_warn.txt" ]; then
        bad=""
        while IFS= read -r n; do [ -n "$n" ] && { grep -qF -- "$n" "$log" || bad="$bad [$n]"; }; done < "$src/expect_warn.txt"
        if [ -n "$bad" ]; then printf 'FAIL %s\n' "$cname: 诊断缺少 $bad" > "$out"; return 0; fi
    fi
    if [ -f "$src/assert_gen.txt" ]; then
        if ! genbad=$(check_gen "$dir" "$src/assert_gen.txt"); then
            printf 'FAIL %s\n' "$cname: 生成 C 断言未命中$genbad" > "$out"; return 0
        fi
    fi
    if [ -f "$dir/abi_check.sh" ]; then
        if ! ( cd "$dir" && SINTER="$SINTER" CC="${CC:-gcc}" sh ./abi_check.sh ) >>"$log" 2>&1; then
            printf 'FAIL %s\n' "$cname: abi_check.sh 失败（$log）" > "$out"; return 0
        fi
    fi
    printf 'PASS %s\n' "$cname" > "$out"
}

# Every BATCH cases share one worker process; workers run in parallel and each
# case writes its own result file, so the output stays deterministic.
run_batch() {
    while [ "$#" -gt 0 ]; do
        run_case "$1"
        shift
    done
}

mkdir -p "$WORK/results"
caselist="$WORK/cases.txt"
: > "$caselist"
for src in "$ROOT"/tests/cases/*; do
    [ -d "$src" ] || continue
    cname=$(basename "$src")
    if [ -n "${SINTERHOOK_TEST_FILTER:-}" ]; then
        printf '%s\n' "$cname" | grep -Eq "$SINTERHOOK_TEST_FILTER" || continue
    fi
    printf '%s\n' "$src" >> "$caselist"
done

batch=${SINTERHOOK_BATCH:-4}
set --
while IFS= read -r src; do
    set -- "$@" "$src"
    if [ "$#" -ge "$batch" ]; then
        run_batch "$@" &
        set --
    fi
done < "$caselist"
if [ "$#" -gt 0 ]; then run_batch "$@" & fi
wait

while IFS= read -r src; do
    cname=$(basename "$src")
    out="$WORK/results/$cname"
    line=$(sed -n '1p' "$out" 2>/dev/null)
    case "$line" in
        PASS\ *) note PASS "${line#PASS }"; pass=$((pass+1)) ;;
        FAIL\ *) note FAIL "${line#FAIL }"; fail=$((fail+1)) ;;
        *) note FAIL "$cname: 无结果"; fail=$((fail+1)) ;;
    esac
done < "$caselist"

echo
echo "SinterHook: 通过 $pass，失败 $fail"
[ "$fail" -eq 0 ]
