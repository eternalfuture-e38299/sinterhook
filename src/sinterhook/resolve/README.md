# resolve/

地址解析，主力路径是 ELF 自解析。

当前文件：

- `../resolve.sinter`：`resolveSymbol(lib, sym, ver)` 编排与 `ResolvedSymbol`。
- `fallback.sinter`：dlsym / GetProcAddress 直通。
- `elf.sinter`：ELF 自解析（maps 基址、`.dynsym`/`.symtab`、版本、GOT）。
- `macho.sinter`：Mach-O 源码就绪，未在 Apple 平台验证。
- `pe.sinter`：PE/COFF 源码就绪，未在 Windows 验证。
- `wasm.sinter`：占位，报 `E_HOOK_UNSUPPORTED_FMT`。

约定：

- 顺序：`dlsym` → `android_dlopen_ext` → `dlvsym` → ELF 自解析 →
  PLT/GOT → TLS/TSD 探测 → linker `solist`/`soinfo` → ART/JNI。
- ELF 路径必须真正解析 `/proc/self/maps` 的模块基址与 `.dynsym`/`.symtab`
  重定位，不能只读基址。
- 任一路失败只降级；全失败报 `E_HOOK_RESOLVE`。
- linker 私有 ABI 不可用报 `E_HOOK_LINKER_ABI`，架构不支持报
  `E_HOOK_UNSUPPORTED_ARCH`。
- 禁用 `libnativebridge` / `libndk_translation` 私有 ABI。
- 平台分派用 `comptime` / `specialize`，不写运行时 if-else 链。

规划见 `../../PLAN.md`。
