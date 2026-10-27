# sort.S - bubble sort of 32 words, a0 = 1 if the result is sorted
# EXPECT x10 0x00000001
# Memory-heavy: the array (0x00..0x7f) is filled with xorshift32
# pseudo-random numbers, sorted in place (unsigned), then checked.
    .text
    .globl _start
    .equ N, 32
_start:
    # --- fill a[0..N-1] with xorshift32 values ---
    li   t0, 0              # address
    li   t1, N*4            # end address
    li   t2, 0x2545f491     # seed
fill:
    slli t3, t2, 13
    xor  t2, t2, t3
    srli t3, t2, 17
    xor  t2, t2, t3
    slli t3, t2, 5
    xor  t2, t2, t3
    sw   t2, 0(t0)
    addi t0, t0, 4
    bne  t0, t1, fill

    # --- bubble sort, unsigned ascending ---
    li   s0, N-1            # passes left
outer:
    li   t0, 0              # address of a[j]
    slli t1, s0, 2          # end address for this pass
inner:
    lw   t2, 0(t0)
    lw   t3, 4(t0)
    bgeu t3, t2, no_swap
    sw   t3, 0(t0)
    sw   t2, 4(t0)
no_swap:
    addi t0, t0, 4
    bne  t0, t1, inner
    addi s0, s0, -1
    bnez s0, outer

    # --- check: a0 = 1 if a[i] <= a[i+1] for all i ---
    li   a0, 1
    li   t0, 0
    li   t1, (N-1)*4
check:
    lw   t2, 0(t0)
    lw   t3, 4(t0)
    bgeu t3, t2, check_ok
    li   a0, 0
check_ok:
    addi t0, t0, 4
    bne  t0, t1, check
halt:
    j    halt
