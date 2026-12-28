/* the same, but the data stands behind the code, in program memory. Only for rv32ui/fence_i:
   that test runs instructions that it has written into its own data. */
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x00000000;
  .text : { *(.text.init) *(.text) . = ALIGN(64); *(.data) }
  .data 0x00010000 : { *(.bss) }
  _end = .;
  .tohost 0x10000000 (NOLOAD) : { *(.tohost) }
}
