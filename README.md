// SPDX-License-Identifier: MIT
// Copyright (c) 2026 eternalfuture-e38299

# SinterHook

**English** | [中文](#sinterhook-中文)

SinterHook is an **independent external package** for the Sinter language.
It does not live in `packages/std`, is not exported through `.sinterlib`, and
is not exposed by `import std`. Symbols are produced only when the `hook`
feature is enabled; otherwise the facade compiles to nothing.

- Author / maintainer: **eternalfuture-e38299**
- Version: 0.1.0
- Output: plain C (no VM, no GC)
- Location: `sinterhook`

## Install

```toml
[package]
features = ["full", "hook"]

[dependencies]
std = { version = "1.8.0", source = "path:.../packages/std" }
sinterhook = { version = "0.1.0", source = "path:.../sinterhook" }
```

```sinter
import sinterhook
```

Without `hook` / `hook_full` / `full` in `features`, no dispatch symbol and
no backend C is generated.

## Public API (Sinter side, no C header)

```sinter
// Bare inline entries (no signature, identity pass-through)
hook(target, replace) -> HookId
hookWithOrig(target, replace) -> (HookId, orig)
hookPlt(target, replace) -> HookId
instrument(addr, cb) -> HookId
unhook(id) -> bool
origOf(id) -> fnptr

// Six forms (after / around require a Sig)
before(t, rep)              -> HookId
after(t, rep, sig)          -> HookId
around(t, rep, sig)         -> HookId
condition(t, pred)          -> HookId
pipeline(t, reps)           -> []HookId
onion(t, reps, sig)         -> []HookId
```

- Mechanism: `Inline` (default entry rewrite + trampoline), `PltGot` (GOT slot
  rewrite), `Virtual` (function-pointer slot).
- Argument limit: 1024 registrations by default (`setLimit`, 0 = unlimited);
  recursion depth 8 (`setMaxDepth`), excess reports `E_HOOK_RECURSION`.
- Order: before -> condition -> pipeline -> around/onion prologue ->
  `call_orig` (target entered once) -> around/onion epilogue (reverse) ->
  after (reverse). Same-form layers run by `priority`, then registration order.
- Actions: `Continue`, `Skip(ret)`, `Redirect(alias)`, `Defer(ms)`,
  `RewriteArgs`, `RewriteRet(ret)`.
- Snapshot accessors: `arg(i)`, `farg(i)`, `stackArg(i)`, `hasFarg(i)`,
  `retPtr()`, `setRet(v)`, `setFret(v)`, `callOrig(...)`.
- Full details: [docs/API.md](docs/API.md).

## Mechanism status

| Mechanism | Status |
|---|---|
| Inline (x86_64, AArch64, ARM32) | Implemented, host + device verified |
| PltGot | Implemented, host + device verified |
| Virtual | Implemented |
| Linker / Breakpoint / Epilogue / Syscall / Debug / HwBreakpoint | Recognized, reports `E_HOOK_UNSUPPORTED_API` |
| TrampolineBt / Vfs / Netlink / Net / Bpf | Recognized, reports `E_HOOK_UNSUPPORTED_API` |
| Bytecode / BytecodePost | Placeholder, reports `E_HOOK_UNSUPPORTED_API` |
| Syscall + Onion | Placeholder, reports `E_HOOK_UNSUPPORTED_API` |

Unsupported mechanisms fail loudly; they are never silently skipped.

## Address resolution

`resolveSymbol(lib, sym, ver)` tries, in platform order: dlsym /
GetProcAddress, ELF self-parsing (`/proc/self/maps` + `.dynsym` / `.symtab` +
version tables + GOT), then Mach-O / PE. All routes failing reports
`E_HOOK_RESOLVE`.

| Backend | Status |
|---|---|
| `resolve/elf.sinter` | Linux host and Android arm64 device (same namespace) |
| `resolve/fallback.sinter` | dlsym / GetProcAddress |
| `resolve/macho.sinter` | Source ready, cross-compiled; QEMU macOS run not done |
| `resolve/pe.sinter` | Wine 64/Wow64 forwarder + IAT asserts pass; **not** Windows-verified |
| `resolve/wasm.sinter` | Placeholder, reports `E_HOOK_UNSUPPORTED_FMT` |

## Tests

SinterHook is an independent project: its test tree lives in `tests/` and is
not part of `Sinter/tests/`.

```sh
sh tests/check.sh ../Sinter/build/install/sinter/sinter
```

`tests/check.sh` is SinterHook's own gate and does not call
`Sinter/tests/check.sh`. Wine, QEMU and device suites live in `tests/wine`,
`tests/qemu` and `tests/device`, each with its own `run.sh`.

## Verified environments

- Host gate: **39/0** on x86_64 Linux.
- Device: **vivo V2166A**, Android 12 / SDK 31, page size 4096, arm64-v8a and
  armeabi-v7a (reports in `reports/`).
- Wine (WINE_HOST): PE export/forwarder/IAT only; not Windows.
- QEMU macOS: not run (no image).

Not verified: PAC/BTI/MTE, 16 KiB pages, cross-namespace, riscv64,
armeabi/MIPS, Mach-O on real hardware, Windows on real hardware, ARM32
hard-float on hardware, i386 floating-point return. QEMU and host results
never stand in for device results.

---

# SinterHook 中文

SinterHook 是 Sinter 语言的**独立外部包**：不在 `packages/std`，不经
`.sinterlib` 导出，也不被 `import std` 暴露。只有启用 `hook` feature 才产生
符号，否则 facade 编译为空。

- 作者 / 维护者：**eternalfuture-e38299**
- 版本：0.1.0
- 产物：普通 C（无 VM / GC）
- 位置：`sinterhook`

## 引入

与上方 `sinter.toml` / `import sinterhook` 相同；`features` 中没有
`hook` / `hook_full` / `full` 时不生成分发符号与后端 C。

## 公开面（Sinter 侧，无 C 头）

- 裸 inline 六入口：`hook` / `hookWithOrig` / `hookPlt` / `instrument` /
  `unhook` / `origOf`。
- 六形态：`before` / `after` / `around` / `condition` / `pipeline` / `onion`
  （after、around 必须给 `Sig`）。
- 机制：`Inline`（入口改写 + 跳板）、`PltGot`（GOT 槽改写）、
  `Virtual`（函数指针槽）。
- 默认上限 1024 个注册项（`setLimit`，0 为不限）；递归深度 8
  （`setMaxDepth`），超限报 `E_HOOK_RECURSION`。
- 调度序：before → condition → pipeline → around/onion prologue →
  `call_orig`（目标只进入一次）→ around/onion epilogue 逆序 → after 逆序。
- 动作：`Continue`、`Skip(ret)`、`Redirect(alias)`、`Defer(ms)`、
  `RewriteArgs`、`RewriteRet(ret)`。
- 快照访问器：`arg(i)`、`farg(i)`、`stackArg(i)`、`hasFarg(i)`、
  `retPtr()`、`setRet(v)`、`setFret(v)`、`callOrig(...)`。
- 完整说明见 [docs/API.md](docs/API.md)。

## 机制状态

| 机制 | 状态 |
|---|---|
| Inline（x86_64 / AArch64 / ARM32） | 已实现，主机 + 真机验 |
| PltGot | 已实现，主机 + 真机验 |
| Virtual | 已实现 |
| Linker / Breakpoint / Epilogue / Syscall / Debug / HwBreakpoint | 已识别，报 `E_HOOK_UNSUPPORTED_API` |
| TrampolineBt / Vfs / Netlink / Net / Bpf | 已识别，报 `E_HOOK_UNSUPPORTED_API` |
| Bytecode / BytecodePost | 占位，报 `E_HOOK_UNSUPPORTED_API` |
| Syscall + Onion | 占位，报 `E_HOOK_UNSUPPORTED_API` |

不可用机制一律明确报错，不静默降级。

## 地址解析

`resolveSymbol(lib, sym, ver)` 按平台顺序尝试 dlsym / GetProcAddress、
ELF 自解析（`/proc/self/maps` + `.dynsym` / `.symtab` + 版本表 + GOT），
再到 Mach-O / PE；全部失败报 `E_HOOK_RESOLVE`。各后端状态与上表相同。

## 测试与验证

- 独立门禁：`sh tests/check.sh ../Sinter/build/install/sinter/sinter`，
  不调用 `Sinter/tests/check.sh`。
- 主机门禁：x86_64 Linux **39/0**。
- 真机：**vivo V2166A**，Android 12 / SDK 31，页 4096，arm64-v8a 与
  armeabi-v7a 双 ABI（报告见 `reports/`）。
- Wine（WINE_HOST）：只验 PE 导出/forwarder/IAT，不等于 Windows。
- QEMU macOS：未运行（无镜像）。

未验证：PAC/BTI/MTE、16 KiB 页、跨 namespace、riscv64、armeabi/MIPS、
Mach-O 真机、Windows 真机、ARM32 硬浮点真机、i386 浮点返回。QEMU 与主机
结果不冒充真机结果。
