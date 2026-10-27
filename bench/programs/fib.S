# fib.S - a0 = fib(15) = 610, computed recursively
# EXPECT x10 0x00000262
# Call/return heavy: jal/jalr plus stack loads/stores (stack grows down from 0x100).
    .text
    .globl _start
_start:
    li   sp, 0x100
    li   a0, 15
    jal  ra, fib
halt:
    j    halt

# int fib(int n) { return n < 2 ? n : fib(n-1) + fib(n-2); }
fib:
    li   t0, 2
    blt  a0, t0, fib_ret
    addi sp, sp, -12
    sw   ra, 8(sp)
    sw   s0, 4(sp)
    sw   s1, 0(sp)
    mv   s0, a0
    addi a0, s0, -1
    jal  ra, fib
    mv   s1, a0             # fib(n-1)
    addi a0, s0, -2
    jal  ra, fib
    add  a0, a0, s1         # fib(n-1) + fib(n-2)
    lw   s1, 0(sp)
    lw   s0, 4(sp)
    lw   ra, 8(sp)
    addi sp, sp, 12
fib_ret:
    ret
