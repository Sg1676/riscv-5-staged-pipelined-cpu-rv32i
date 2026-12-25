OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x0;
  .text.init : { *(.text.init) }
  .text : { *(.text*) }
  .rodata : { *(.rodata*) *(.srodata*) }
  . = ALIGN(16);
  .data : { *(.data*) *(.sdata*) }
  . = ALIGN(16);
  __bss_start = .;
  .bss : { *(.sbss*) *(.bss*) *(COMMON) }
  . = ALIGN(16);
  _end = .;
}
