# imem_write.S - step 8e-1: the CPU writes instructions into imem with sw, then runs them.
#
# It stores this 4-instruction routine at 0x100 (where a loaded program will start):
#     0x100  addi a0, zero, 42      02a00513
#     0x104  lui  t0, 0x10000       100002b7
#     0x108  sw   a0, 4(t0)         00a2a223   -> EXIT (0x1000_0004) = 42
#     0x10c  j    .                 0000006f
# plus two decoys: a store to 0x900, which is imem too since step 15a-3 (64 KB) but must not
# land on 0x100 (it would if MEM_SIZE stayed 512), one to 0x8100 (32 KB above the routine), and a store to RAM at 0x1_0100, which must
# not write imem at all. Then three stores to RAM, 16 KB and more apart: they must land in
# three different rows (they would not if dmem stayed 4096 words). The LAST store into imem is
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
        li   t2, 0x900              # decoy 1: imem, but not 0x100
        li   t1, -1
        sw   t1, 0(t2)
        li   t2, 0x8100             # decoy 1b: imem, 32 KB above the routine
        sw   t1, 0(t2)
        li   t2, 0x10100            # decoy 2: RAM, not imem
        sw   t1, 0(t2)
        li   t2, 0x10000            # RAM: first word
        li   t1, 0x11
        sw   t1, 0(t2)
        li   t2, 0x14000            # RAM: 16 KB further
        li   t1, 0x22
        sw   t1, 0(t2)
        li   t2, 0x1fffc            # RAM: last word
        li   t1, 0x33
        sw   t1, 0(t2)
        li   t1, 0x0000006f         # j .
        sw   t1, 12(t0)             # the last store into imem ...
        jalr zero, 0(t0)            # ... and right behind it, the jump to 0x100
