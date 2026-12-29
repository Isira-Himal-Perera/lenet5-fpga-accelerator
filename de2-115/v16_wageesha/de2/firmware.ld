ENTRY(_start)
SECTIONS {
 . = 0;
 .text : { *(.entry) *(.text*) }
 .forbidden : { *(.data*) *(.bss*) *(.rodata*) *(.sdata*) *(.sbss*) }
 ASSERT(SIZEOF(.forbidden) == 0, "scheduler must be register only")
 /DISCARD/ : { *(.comment*) *(.riscv.attributes*) }
}
