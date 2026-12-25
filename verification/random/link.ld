OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x0;
  .text.init : { *(.text.init) }
  .text      : { *(.text*) }
  . = ALIGN(0x1000);
  .data      : { *(.data*) *(.sdata*) }
  . = ALIGN(16);
  .tohost    : { *(.tohost) }
  _end = .;
}
