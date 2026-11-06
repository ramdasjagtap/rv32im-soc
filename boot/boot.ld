/* boot.ld - where the bootloader goes: imem 0x000 .. 0x1FF (128 words).
 * boot_start.S first, because the CPU starts at address 0 after reset.
 * Programs that the bootloader loads start at 0x200. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY { BOOT (rx) : ORIGIN = 0x000, LENGTH = 0x200 }
SECTIONS
{
  .text : {
    KEEP(*(.text.start))
    *(.text .text.*)
  } > BOOT
  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > BOOT
  .data   : { *(.data .data.* .sdata .sdata.*) } > BOOT
  .bss    : { *(.bss .bss.* .sbss .sbss.* COMMON) } > BOOT
  /DISCARD/ : { *(.comment) *(.riscv.attributes) *(.note*) *(.eh_frame*) }
}
