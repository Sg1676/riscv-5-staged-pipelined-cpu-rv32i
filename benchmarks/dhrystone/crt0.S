  .section .text.init
  .globl _start
_start:
  li   sp, 0x001FF000          # stack below the marker word, top of 2 MiB harness RAM
  la   t0, __bss_start
  la   t1, _end
1: bgeu t0, t1, 2f
  sw   zero, 0(t0)
  addi t0, t0, 4
  j    1b
2: call main
  nop; nop; nop; nop; nop
  .globl rvmodel_halt_loop
rvmodel_halt_loop: j rvmodel_halt_loop
