/* link_boot.ld - like link.ld, for programs that the BOOTLOADER loads over the UART
 * (sw/build.sh with BOOT=1, then sw/load.py): the code starts at 0x200, after the
 * bootloader (boot/boot.c, 0x000 .. 0x1FF), and imem (64 KB since step 15a-3) has
 * 16,256 words left for it.
 * Everything in data memory is the same as in link.ld: the bootloader writes .rodata and
 * .data there, crt0.S clears .bss.
 *
 *   ROM  0x0000_0200  63.5 KB instructions (.text)           -> instruction memory
 *   RAM  0x0001_0000  64 KB   constants, globals, stack       -> data memory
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
  ROM (rx)  : ORIGIN = 0x00000200, LENGTH = 0xFE00  /* 16256 words: imem 0x200 .. 0xFFFF */
  RAM (rw)  : ORIGIN = 0x00010000, LENGTH = 64K
}

SECTIONS
{
  .text : {
    KEEP(*(.text.start))        /* crt0.S first: the bootloader jumps to 0x200 */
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
