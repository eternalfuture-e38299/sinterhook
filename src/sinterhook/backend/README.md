# backend/

挂载机制后端。这里是唯一允许 `embed C` / 汇编的区域之一（另一处是
`platform/`）。

约定：

- 每个机制一个模块：`slot` / `pltgot` / `breakpoint` / `epilogue` /
  `syscall` / `hwbreakpoint` / `debug` / `trampolinebt` / `vfs` /
  `netlink` / `net` / `bpf`。
- 后端只负责 install / uninstall / call_orig / 能力探测，不复制形态路由。
- 不可用必须按降级链上报，不静默跳过。
- `bytecode` 与 `bytecode_post` 不在此目录实现，只保留占位诊断。
- 卸载后必须可验证零残留：断点、GOT 槽、trampoline 全部恢复。

规划见 `../../PLAN.md`。
