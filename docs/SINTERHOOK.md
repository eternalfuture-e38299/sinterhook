# SinterHook（外部包）

`sinterhook` 是多模式函数拦截框架的 0.1.0 实现，**不属于 std**，
`import std` 不会暴露任何 SinterHook 符号；未启用 `hook` feature 时 facade
编译为空。作者与维护者：**eternalfuture-e38299**（MIT）。
实施规划、差距矩阵与目标模块布局见 `sinterhook/PLAN.md`。

```toml
[package]
features = ["full", "hook"]

[dependencies]
sinterhook = { version = "0.1.0", source = "path:.../sinterhook" }
```

```sinter
import sinterhook
```

## 当前实现

- 六种形态入口：`before` / `after` / `around` / `condition` / `pipeline` /
  `onion`，统一有序表与 `HookId`。
- 同一目标多 hook 共存：`priority` 升序，缺省注册序；重复体
  `W_HOOK_DUP`，同形态同优先级 `W_HOOK_ORDER`，均不覆盖。
- 固定调度序：before 正序 → condition/pipeline → around/onion prologue →
  `call_orig` 一次 → around/onion epilogue 逆序 → after 逆序。
- around / onion 用同一 `HookCtx` 的 `phase()` 标记两段；pipeline 目前
  只按层执行，尚未做 bytes/Image/Pcm 传递。
- 动作：Continue / Skip / Redirect / Defer / RewriteArgs / RewriteRet；
  `ShortCircuit` 默认短路，`Collect` 继续并收集 Skip 值。
- 独立/全部卸载，恢复原生函数指针槽；目标函数字节从不改写。
- 诊断：`E_HOOK_SLOT`、`E_HOOK_DEPTH`、`E_HOOK_RECURSION`、
  `E_HOOK_UNSUPPORTED_API`、`E_HOOK_UNSUPPORTED_FMT`、`E_HOOK_RESOLVE`、
  `W_HOOK_DUP`、`W_HOOK_ORDER`。
- feature 关闭零符号/零后端源码。

## 未实现（明确报错，不静默）

真正机制目前只有 **Virtual/function-slot**。Linker、PLT/GOT、breakpoint、
epilogue、syscall、debug、硬件断点、trampoline_bt、vfs、netlink、net、bpf
均只识别名称并报 `E_HOOK_UNSUPPORTED_API`；bytecode / bytecode_post 与
syscall+onion 是占位报错。地址解析已有 fallback 与 ELF 自解析（Linux
主机验证），Mach-O/PE 源码就绪但未在对应平台验证，Wasm 报
`E_HOOK_UNSUPPORTED_FMT`；GOT 改写、ptrace/seccomp/perf、PAC/BTI、
Android 四 ABI、16 KiB 页对齐和 ROM 报表尚未实现或验证；文档不声称已通过。

## 测试

`tests/cases/sinterhook*` 覆盖正例、边界、运行期 expected error、多 hook
顺序、嵌套、短路、卸载、六动作、15 个机制占位与 feature 关闭零符号。
测试只在主机验证，Android 构建与真机结果未修改。
