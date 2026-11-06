# test_prog.S - the program that tb_boot.v sends through the bootloader (step 8e-2).
# Linked at 0x100 (text) and 0x0001_0000 (data), exactly like a loadable C program.
# It prints the string from its DATA part, so the test sees that both parts arrived:
# the instructions (written into imem) and the data bytes (written into dmem).
# Then it stores 7 to EXIT.

        .equ UART, 0x10001000
        .equ IO,   0x10000000

        .text
        .globl _start
_start:
        li   s0, UART
        la   s1, msg                # in dmem: put there by the bootloader
next:   lbu  a0, 0(s1)
        beqz a0, done
putc:   lw   t0, 4(s0)              # wait while tx_busy
        andi t0, t0, 1
        bnez t0, putc
        sw   a0, 0(s0)
        addi s1, s1, 1
        j    next
done:   lw   t0, 4(s0)              # let the last character leave the pin
        andi t0, t0, 1
        bnez t0, done
        li   t0, IO
        li   a0, 7
        sw   a0, 4(t0)              # EXIT = 7
halt:   j    halt

        .data
msg:    .asciz "Loaded!\n"
