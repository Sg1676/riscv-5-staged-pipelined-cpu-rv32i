// rvmodel_macros.h for the 5-stage RV32I core (no CSRs, no traps, no console).
#ifndef _RVMODEL_MACROS_H
#define _RVMODEL_MACROS_H

// tohost/fromhost: the testbench watches stores to tohost; Sail uses the same symbol (HTIF).
#define RVMODEL_DATA_SECTION \
        .pushsection .tohost,"aw",@progbits;                \
        .balign 8; .global tohost; tohost: .dword 0;         \
        .balign 8; .global fromhost; fromhost: .dword 0;     \
        .popsection;

// STANDARD_SM_SUPPORTED is deliberately NOT defined: the core has no M-mode CSRs,
// so the tests boot and run without touching any CSR.

// No ebreak / semihosting (the core decodes ebreak as a no-op).
// PASS: store 1 to tohost, FAIL: store 3 to tohost, then spin in a self-loop.
#define RVMODEL_HALT_PASS  \
  li x1, 1                ;\
  la t0, tohost           ;\
  sw x1, 0(t0)            ;\
  sw x0, 4(t0)            ;\
  self_loop_pass:         ;\
    j self_loop_pass      ;

#define RVMODEL_HALT_FAIL  \
  li x1, 3                ;\
  la t0, tohost           ;\
  sw x1, 0(t0)            ;\
  sw x0, 4(t0)            ;\
  self_loop_fail:         ;\
    j self_loop_fail      ;

// No console on this core: IO macros are empty.
#define RVMODEL_IO_INIT(_R1, _R2, _R3)
#define RVMODEL_IO_WRITE_STR(_R1, _R2, _R3, _STR_PTR)

#define RVMODEL_ACCESS_FAULT_ADDRESS 0x00000000

// No CLINT/PLIC, no interrupts.
#endif // _RVMODEL_MACROS_H
