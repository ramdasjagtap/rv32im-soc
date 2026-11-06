# imem_write.S - step 8e-1: the CPU writes instructions into imem with sw, then runs them.
#
# It stores this 4-instruction routine at 0x100 (where a loaded program will start):
#     0x100  addi a0, zero, 42      02a00513
#     0x104  lui  t0, 0x10000       100002b7
#     0x108  sw   a0, 4(t0)         00a2a223   -> EXIT (0x1000_0004) = 42
#     0x10c  j    .                 0000006f
# plus one decoy store to 0x900, which has the same low bits as 0x100: if is_imem decodes
# too few address bits, the decoy overwrites the routine. The LAST store into imem is
# directly followed by the jump (the worst case: is the word there before it is fetched?).
# The testbench fills the rest of imem with nops, so a routine that was not written runs
# into nops, never reaches EXIT, and the test says so.

        .text
        .globl _start
_start:
        li   t0, 0x100              # where the routine goes
        li   t1, 0x02a00513         # addi a0, zero, 42
        sw   t1, 0(t0)
        li   t1, 0x100002b7         # lui t0, 0x10000
        sw   t1, 4(t0)
        li   t1, 0x00a2a223         # sw a0, 4(t0)
        sw   t1, 8(t0)
        li   t2, 0x900              # decoy: NOT imem (0x800 and up)
        li   t1, -1
        sw   t1, 0(t2)
        li   t1, 0x0000006f         # j .
        sw   t1, 12(t0)             # the last store into imem ...
        jalr zero, 0(t0)            # ... and right behind it, the jump to 0x100
