# bytes.S - byte/halfword copy and checksum
# EXPECT x10 0x00106ee0
# Fills src[0..63] (0x00) with (i*37 + 11) & 0xff using sb, copies it to
# dst (0x40) with lb/sb, then a0 = sum of lhu(dst[2k]) + sum of lb(dst[i]).
# Expected a0 = 0x00106ee0 (1076960).
    .text
    .globl _start
    .equ SRC, 0x00
    .equ DST, 0x40
    .equ LEN, 64
_start:
    # --- fill ---
    li   t0, SRC
    li   t1, SRC+LEN
    li   t2, 11
fill:
    sb   t2, 0(t0)
    addi t2, t2, 37
    andi t2, t2, 0xff
    addi t0, t0, 1
    bne  t0, t1, fill

    # --- copy ---
    li   t0, SRC
    li   t1, DST
    li   t3, SRC+LEN
copy:
    lb   t2, 0(t0)
    sb   t2, 0(t1)
    addi t0, t0, 1
    addi t1, t1, 1
    bne  t0, t3, copy

    # --- checksum ---
    li   a0, 0
    li   t0, DST
    li   t1, DST+LEN
half_sum:
    lhu  t2, 0(t0)
    add  a0, a0, t2
    addi t0, t0, 2
    bne  t0, t1, half_sum
    li   t0, DST
byte_sum:
    lb   t2, 0(t0)
    add  a0, a0, t2
    addi t0, t0, 1
    bne  t0, t1, byte_sum
halt:
    j    halt
