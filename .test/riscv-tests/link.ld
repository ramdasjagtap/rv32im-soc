/* riscv-tests on this chip: code at 0, data at 0x0001_0000. A store to "tohost" is the result:
   it goes out of the I/O port of soc.v, where tb_riscv_tests.v waits for it. */
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x00000000;
  .text : { *(.text.init) *(.text) }
  . = 0x00010000;
  .data : { *(.data) *(.bss) *(.rodata*) }
  _end = .;
  .tohost 0x10000000 (NOLOAD) : { *(.tohost) }
}
