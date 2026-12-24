# boot_start.S - the first instructions after reset, before the bootloader's main() (boot.c).
#
# Like crt0.S for normal programs, but smaller: the bootloader has no global variables
# (no .data, no .bss: dmem belongs to the program being loaded), so the only thing to set
# up is the stack. It sits at the top of dmem, far away from the program's data, which is
# loaded from 0x0001_0000 upwards.
    .section .text.start
    .globl _start
_start:
    li   sp, 0x00020000         # top of dmem (64 KB at 0x0001_0000)
    j    main                   # main() never returns
