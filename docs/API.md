# SinterHook API

**English** | [中文](#sinterhook-api-中文)

Sinter-side public surface. There is no C public header; SinterHook is not
part of `packages/std`, is not exported through `.sinterlib`, and is not
re-exported by `import std`.

## Types

```sinter
type Mech  = Inline | PltGot
type Cc    = Default | SysV | MsX64 | Cdecl | Stdcall | Thiscall
type ArgTy = I64 | F64 | Ptr | Struct(size, align) | Vararg
type Sig   = { args: []ArgTy, ret: ArgTy | Void, cc: Cc }
```

The user writes `Sig` by hand to describe the real target signature, and the
same signature declares the replacement. The library does not validate it; a
mismatch is UB, exactly like an incompatible native function-pointer cast.

## Bare inline entries (no signature, identity pass-through)

```sinter
hook(target, replace) -> HookId
hookWithOrig(target, replace) -> (HookId, orig)   // orig has the target signature
hookPlt(target, replace) -> HookId
instrument(addr, cb) -> HookId
unhook(id) -> bool
origOf(id) -> fnptr
```

## Form layer

`after` / `around` require a `Sig`; `before` / `condition` / `pipeline` may
omit it.

```sinter
before(t, rep)              -> HookId
after(t, rep, sig)          -> HookId
around(t, rep, sig)         -> HookId
condition(t, pred)          -> HookId
pipeline(t, reps)           -> []HookId
onion(t, reps, sig)         -> []HookId
```

## Snapshot accessors

Integer and floating-point arguments have independent ordinals; a hidden
return pointer never occupies `arg(0)`.

```sinter
ctx.arg(i) -> i64          ctx.farg(i) -> f64
ctx.stackArg(i) -> i64     ctx.hasFarg(i) -> bool
ctx.retPtr() -> ptr       ctx.setRet(v)   ctx.setFret(v)
ctx.callOrig(args...) -> i64 / f64
```

## Self-resolution

```sinter
resolveSymbol(lib, sym, ver) -> (addr, err)
elfGotSlot(lib, sym) -> (slotAddr, err)
```

---

# SinterHook API 中文

Sinter 侧公开面。没有 C 公开头；SinterHook 不在 `packages/std`，不经
`.sinterlib` 导出，也不被 `import std` 再导出。

## 类型

`Mech`（机制）、`Cc`（调用约定）、`ArgTy`（参数类型）、`Sig`（签名）与上方
定义相同。签名契约：用户手写 `Sig` 描述目标真实签名，同一份声明 replace；
库不校验，不一致即 UB（与原生函数指针转换同）。

## 裸 inline 六入口

`hook`、`hookWithOrig`（回填 orig 指针）、`hookPlt`、`instrument`、
`unhook`、`origOf`，均不带签名、恒等透传。

## 六形态

`before` / `after` / `around` / `condition` / `pipeline` / `onion`；
after 与 around 必须提供 `Sig`，其余可省。

## 快照访问器

整数与浮点参数序号各自独立；隐藏返回指针不占 `arg(0)`：
`arg(i)`、`farg(i)`、`stackArg(i)`、`hasFarg(i)`、`retPtr()`、`setRet(v)`、
`setFret(v)`、`callOrig(...)`。

## 自解析

`resolveSymbol(lib, sym, ver)` 返回地址或错误；`elfGotSlot(lib, sym)`
返回 GOT 槽地址或错误。
