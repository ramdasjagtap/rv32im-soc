/* link.ld - memory map for running C on the RV32I CPU
 *
 *   ROM  0x0000_0000  16 KB   instructions (.text)           -> instruction memory
 *   RAM  0x0001_0000  16 KB   constants, globals, stack       -> data memory
 *   I/O  0x1000_0000          console, exit, cycle counter   (see runtime.h)
 *
 * The CPU has separate instruction and data memories and a load can only read
 * data memory, so read-only data (.rodata) goes to RAM too. Its starting
 * contents (.rodata + .data) are loaded into RAM before the program starts.
 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
  ROM (rx)  : ORIGIN = 0x00000000, LENGTH = 16K
  RAM (rw)  : ORIGIN = 0x00010000, LENGTH = 16K
}

SECTIONS
{
  .text : {
    KEEP(*(.text.start))        /* crt0.S first: execution starts at address 0 */
    *(.text .text.*)
  } > ROM

  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > RAM
  .data   : { *(.data .data.* .sdata .sdata.*) } > RAM

  .bss (NOLOAD) : {
    . = ALIGN(4);
    __bss_start = .;
    *(.bss .bss.* .sbss .sbss.* COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > RAM

  __stack_top = ORIGIN(RAM) + LENGTH(RAM);   /* the stack grows down from the top of RAM */

  /DISCARD/ : { *(.comment) *(.riscv.attributes) *(.note*) *(.eh_frame*) }
}
