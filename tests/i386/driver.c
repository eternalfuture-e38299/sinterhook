// Standalone i386 entry driver (plan A): no Sinter compiler involved.
// Mirrors the entry asm in src/sinterhook/backend/slot.sinter so the
// stack-argument/return/ESP semantics can be verified under qemu-i386.
#include <stdint.h>
#include <stdio.h>

typedef struct {
    int64_t arg[8]; double farg[8]; int64_t ret; double fret;
    int64_t retPtr; int64_t sp; int64_t slot; int64_t thisVal; int64_t popBytes;
} sh_snap;

static int64_t (*g_cb)(void*);
static void* g_orig;

static int target3(int a, int b, int c) { volatile int v = a + b + c; return v; }
static int target5(int a, int b, int c, int d, int e) { volatile int v = a+b+c+d+e; return v; }

int64_t sh_snap_run(int64_t slot, void* vp) {
    sh_snap* p = (sh_snap*)vp;
    if (p->slot != slot) return -1;
    p->ret = g_cb ? g_cb(vp) : 0;
    return p->ret;
}

#define PROLOGUE(N) \
        "subl $192, %esp\n\t" \
        "movl %ecx, 168(%esp)\n\t" \
        "movl %edi, 184(%esp)\n\t" \
        "movl %esi, 188(%esp)\n\t" \
        "movl $0, 176(%esp)\n\t" "movl $0, 180(%esp)\n\t" \
        "xorl %eax, %eax\n\t" \
        "leal 64(%esp), %edi\n\t" \
        "movl $22, %ecx\n\t" \
        "rep stosl\n\t" \
        "leal 196(%esp), %esi\n\t" \
        "movl %esp, %edi\n\t" \
        "movl $16, %ecx\n\t" \
        "1:\n\t" \
        "movl (%esi), %eax\n\t" \
        "movl %eax, (%edi)\n\t" \
        "movl $0, 4(%edi)\n\t" \
        "addl $4, %esi\n\t" \
        "addl $8, %edi\n\t" \
        "decl %ecx\n\t" \
        "jnz 1b\n\t" \
        "leal 196(%esp), %eax\n\t" \
        "movl %eax, 152(%esp)\n\t" "movl $0, 156(%esp)\n\t" \
        "movl $" #N ", 160(%esp)\n\t" "movl $0, 164(%esp)\n\t" \
        "movl %esp, %eax\n\t" \
        "subl $12, %esp\n\t" \
        "movl $" #N ", 0(%esp)\n\t" \
        "movl $0, 4(%esp)\n\t" \
        "movl %eax, 8(%esp)\n\t" \
        "call sh_snap_run\n\t" \
        "addl $12, %esp\n\t" \
        "addl $192, %esp\n\t" \
        "movl -64(%esp), %eax\n\t" \
        "movl -60(%esp), %edx\n\t" \
        "movl -8(%esp), %edi\n\t" \
        "movl -4(%esp), %esi\n\t"

#define ENTRY_CDECL(N) \
__attribute__((naked)) static void cdecl_##N(void) { \
    __asm__ volatile(PROLOGUE(N) "ret\n\t"); }

#define ENTRY_STDCALL(N, B) \
__attribute__((naked)) static void stdcall_##N(void) { \
    __asm__ volatile(PROLOGUE(N) "ret $" #B "\n\t"); }

#define ENTRY_THISCALL(N, B) \
__attribute__((naked)) static void thiscall_##N(void) { \
    __asm__ volatile(PROLOGUE(N) "ret $" #B "\n\t"); }

ENTRY_CDECL(0)
ENTRY_STDCALL(1, 12)
ENTRY_THISCALL(2, 8)

typedef int64_t (*f3)(int, int, int);
typedef int64_t (*f5)(int, int, int, int, int);
typedef int64_t (__attribute__((stdcall)) *fs3)(int, int, int);
typedef int64_t (__attribute__((thiscall)) *ft3)(void*, int, int);

static inline uintptr_t get_esp(void) {
    uintptr_t v; __asm__ volatile("movl %%esp, %0" : "=r"(v)); return v;
}

static int64_t cb3(void* vp) {
    sh_snap* p = (sh_snap*)vp;
    return target3((int)p->arg[0], (int)p->arg[1], (int)p->arg[2]);
}
static int64_t cb5(void* vp) {
    sh_snap* p = (sh_snap*)vp;
    return target5((int)p->arg[0], (int)p->arg[1], (int)p->arg[2],
                   (int)p->arg[3], (int)p->arg[4]);
}
static int64_t cb_this(void* vp) {
    sh_snap* p = (sh_snap*)vp;
    int64_t sum = p->thisVal + p->arg[0];
    return sum;
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    uintptr_t a, b;

    f3 f = (f3)(void*)cdecl_0;
    g_cb = cb3;
    a = get_esp(); int64_t r3 = f(1, 2, 3); b = get_esp();
    printf("cdecl3=%lld\n", (long long)r3);
    printf("esp3=%d\n", a == b);

    int64_t t = 0;
    a = get_esp();
    for (int i = 0; i < 1000; i++) t += f(1, 2, 3);
    b = get_esp();
    printf("sum3=%lld\n", (long long)t);
    printf("drift3=%d\n", a == b);

    f5 g = (f5)(void*)cdecl_0;
    g_cb = cb5;
    a = get_esp(); int64_t r5 = g(1, 2, 3, 4, 5); b = get_esp();
    printf("cdecl5=%lld\n", (long long)r5);
    printf("esp5=%d\n", a == b);

    int64_t s = 0;
    a = get_esp();
    for (int i = 0; i < 1000; i++) s += g(1, 2, 3, 4, 5);
    b = get_esp();
    printf("sum5=%lld\n", (long long)s);
    printf("drift5=%d\n", a == b);

    // Windows-style call sites: the callee pops (stdcall ret 12 / thiscall
    // ret 8), so the asm block must not adjust esp afterwards.
    g_cb = cb3;
    int32_t rs = 0;
    a = get_esp();
    __asm__ volatile(
        "pushl $3\n\t" "pushl $2\n\t" "pushl $1\n\t"
        "call *%1\n\t"
        : "=a"(rs) : "b"((void*)stdcall_1) : "ecx", "edx", "memory");
    b = get_esp();
    printf("stdcall3=%d\n", (int)rs);
    printf("esp-std=%d\n", a == b);

    // thiscall: ECX carries this (100), arg(0)/arg(1) are the stack args.
    g_cb = cb_this;
    int32_t rt = 0;
    a = get_esp();
    __asm__ volatile(
        "movl $100, %%ecx\n\t"
        "pushl $3\n\t" "pushl $2\n\t"
        "call *%1\n\t"
        : "=a"(rt) : "b"((void*)thiscall_2) : "ecx", "edx", "memory");
    b = get_esp();
    printf("this-sum=%d\n", (int)rt);
    printf("esp-this=%d\n", a == b);
    return 0;
}
