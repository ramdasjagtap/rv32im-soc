# sum.S - a0 = 1 + 2 + ... + 100 = 5050
# EXPECT x10 0x000013ba
# Tight ALU + branch loop (3 instructions per iteration).
    .text
    .globl _start
_start:
    li   a0, 0              # sum
    li   t0, 1              # i
    li   t1, 101            # limit
loop:
    add  a0, a0, t0
    addi t0, t0, 1
    bne  t0, t1, loop
    sw   a0, 0(zero)        # keep the result in dmem as well
halt:
    j    halt
