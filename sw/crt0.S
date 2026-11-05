# crt0.S - the code that runs before main()
#
# After reset the PC is 0, so this is the first instruction the CPU executes.
#   1. set the stack pointer to the top of RAM
#   2. clear .bss (global variables that start at 0)
#   3. call main()
#   4. wait until the UART has sent the last character
#   5. write main's return value to the EXIT register (ends the simulation)
    .section .text.start
    .globl _start
_start:
    la   sp, __stack_top        # 1. stack pointer

    la   t0, __bss_start        # 2. clear .bss, one word at a time
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b

2:  call main                   # 3. run the C program

    li   t0, 0x10001004         # 4. UART STATUS: wait while tx_busy = 1, so the
4:  lw   t1, 0(t0)              #    last character is not cut off by EXIT
    andi t1, t1, 1
    bnez t1, 4b

    li   t0, 0x10000004         # 5. EXIT register (a0 is still main's return value)
    sw   a0, 0(t0)
3:  j    3b                     # stay here (in case nothing is listening)
