# fact.S - a0 = 12! = 479001600 (0x1c8cfc00)
# EXPECT x10 0x1c8cfc00
# RV32I has no MUL, so multiplication is a shift-and-add subroutine:
# shifts, logic ops, branches and calls.
    .text
    .globl _start
_start:
    li   s0, 12             # n
    li   s1, 1              # acc
fact_loop:
    mv   a0, s1
    mv   a1, s0
    jal  ra, mul
    mv   s1, a0
    addi s0, s0, -1
    bnez s0, fact_loop
    mv   a0, s1
    sw   a0, 0(zero)
halt:
    j    halt

# a0 = a0 * a1 (unsigned shift-and-add)
mul:
    li   t0, 0
mul_loop:
    andi t1, a1, 1
    beqz t1, mul_skip
    add  t0, t0, a0
mul_skip:
    slli a0, a0, 1
    srli a1, a1, 1
    bnez a1, mul_loop
    mv   a0, t0
    ret
