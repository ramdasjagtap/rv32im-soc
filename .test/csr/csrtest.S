# csrtest.S - self-checking test of the Zicsr instructions and the counters (step 9a).
#
# The single-cycle reference has no CSRs, so this program checks itself:
#   x30 = number of the test that is running
#   x31 = 1 when every test passed, 2 when a test failed (x30 tells which)
# At the end the program loops at `done`. Run it with .test/run_csr.sh (make test-csr).
#
# Part A, tests 1-11:  the six instructions on mscratch (0x340). nops between the
#                      instructions, so no forwarding or stalls are involved yet.
# Part B, tests 12-21: the same instructions inside the pipeline, with no nops:
#                      forwarding into and out of a CSR instruction, a load-use stall,
#                      a divide, CSR instructions behind a taken branch.
# Part C, tests 22-35: mcycle/mcycleh, minstret/minstreth and their read-only copies
#                      cycle, cycleh, instret, instreth (0xC00, 0xC80, 0xC02, 0xC82).
#
# Every check is written so that an X (unknown) value fails: a branch on X is never
# taken, so the program jumps to `fail` unless the value is exactly right.

.macro CHECK reg, val          # if (reg != val) goto fail
  li    x29, \val
  beq   \reg, x29, 99f
  j     fail
99:
.endm

.macro CHECKRANGE reg, lo, hi  # if (reg < lo || reg > hi) goto fail   (unsigned)
  li    x29, \lo
  sub   x29, \reg, x29         # reg - lo, as unsigned
  li    x28, (\hi - \lo + 1)
  bltu  x29, x28, 99f
  j     fail
99:
.endm

.macro TEST n
  li    x30, \n
.endm

.macro NOPS                    # enough for a result to reach the register file
  nop
  nop
  nop
  nop
.endm

.globl _start
_start:
  li    x31, 0

  # ================= Part A: the six instructions, one at a time =================

  TEST 1                         # csrrw: rd gets the OLD value
  li    x1, 0x12345678
  li    x3, 0xCAFEF00D
  NOPS
  csrrw x0, mscratch, x1         # mscratch = 0x12345678   (this is "csrw mscratch, x1")
  NOPS
  csrrw x2, mscratch, x3         # x2 = 0x12345678, mscratch = 0xCAFEF00D
  NOPS
  CHECK x2, 0x12345678

  TEST 2                         # csrrw: the CSR gets the NEW value
  csrrw x4, mscratch, x0         # x4 = 0xCAFEF00D, mscratch = 0
  NOPS
  CHECK x4, 0xCAFEF00D

  TEST 3                         # csrrs: rd gets the old value
  li    x1, 0x0F0
  li    x3, 0x00F
  NOPS
  csrrw x0, mscratch, x1         # mscratch = 0x0F0
  NOPS
  csrrs x2, mscratch, x3         # x2 = 0x0F0, mscratch = 0x0F0 | 0x00F = 0x0FF
  NOPS
  CHECK x2, 0x0F0

  TEST 4                         # csrrs: sets the bits of rs1
  csrrs x4, mscratch, x0         # "csrr x4, mscratch": a pure read
  NOPS
  CHECK x4, 0x0FF

  TEST 5                         # csrrc: rd gets the old value
  li    x3, 0x0F0
  NOPS
  csrrc x2, mscratch, x3         # x2 = 0x0FF, mscratch = 0x0FF & ~0x0F0 = 0x00F
  NOPS
  CHECK x2, 0x0FF

  TEST 6                         # csrrc: clears the bits of rs1
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 0x00F

  TEST 7                         # csrrwi: the 5-bit immediate replaces the CSR
  csrrwi x2, mscratch, 21        # x2 = 0x00F, mscratch = 21 (0b10101)
  NOPS
  CHECK x2, 0x00F
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 21

  TEST 8                         # csrrsi: sets the immediate's bits
  csrrsi x2, mscratch, 10        # x2 = 21, mscratch = 0b10101 | 0b01010 = 31
  NOPS
  CHECK x2, 21
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 31

  TEST 9                         # csrrci: clears the immediate's bits
  csrrci x2, mscratch, 5         # x2 = 31, mscratch = 0b11111 & ~0b00101 = 0b11010 = 26
  NOPS
  CHECK x2, 31
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 26

  TEST 10                        # the immediate is ZERO-extended: 31 stays 31, not -1
  csrrwi x0, mscratch, 31
  NOPS
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 31

  TEST 11                        # the immediate forms use the rs1 FIELD, not register x6
  li    x6, 0x777
  NOPS
  csrrwi x0, mscratch, 6         # rs1 field = 6, but the value written is 6, not x6
  NOPS
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 6

  # ================= Part B: inside the pipeline (no nops) =======================

  TEST 12                        # rs1 forwarded from MEM into a CSR write
  addi  x1, x0, 0x111
  csrrw x0, mscratch, x1
  NOPS
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 0x111

  TEST 13                        # rs1 forwarded from WB into a CSR write
  addi  x1, x0, 0x222
  nop
  csrrw x0, mscratch, x1
  NOPS
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 0x222

  TEST 14                        # load-use stall in front of a CSR write
  li    x1, 0x333
  sw    x1, 0(x0)
  lw    x2, 0(x0)
  csrrw x0, mscratch, x2         # must wait one cycle for the load
  NOPS
  csrrs x4, mscratch, x0
  NOPS
  CHECK x4, 0x333

  TEST 15                        # a CSR result used by the very next instruction
  csrrs x2, mscratch, x0         # x2 = 0x333
  addi  x3, x2, 1                # forwarded from MEM
  CHECK x3, 0x334

  TEST 16                        # a CSR result forwarded from WB, and stored to memory
  csrrs x2, mscratch, x0
  nop
  sw    x2, 4(x0)                # store data forwarded from WB
  lw    x3, 4(x0)
  CHECK x3, 0x333

  TEST 17                        # write, then read back in the very next instruction
  li    x1, 0x444
  csrrw x0, mscratch, x1
  csrrs x2, mscratch, x0         # must already see 0x444
  CHECK x2, 0x444

  TEST 18                        # two CSR instructions back to back: rd gets the old value
  li    x1, 0x555
  li    x3, 0x666
  csrrw x2, mscratch, x1         # x2 = 0x444, mscratch = 0x555
  csrrw x4, mscratch, x3         # x4 = 0x555, mscratch = 0x666
  CHECK x2, 0x444
  CHECK x4, 0x555

  TEST 19                        # CSR instructions behind a taken branch are flushed
  li    x7, 0x777
  li    x9, 0xBAD
  csrrw x0, mscratch, x7         # mscratch = 0x777
  beq   x0, x0, 1f               # taken
  csrrw x7, mscratch, x9         # flushed: neither mscratch nor x7 may change
  csrrwi x7, mscratch, 3         # flushed
1:
  csrrs x2, mscratch, x0
  CHECK x2, 0x777
  CHECK x7, 0x777

  TEST 20                        # a divide result forwarded into a CSR write
  li    x1, 100
  li    x3, 7
  div   x5, x1, x3               # 14, after the divider's stall
  csrrw x2, mscratch, x5         # waits in decode until the divide is done
  csrrs x4, mscratch, x0
  CHECK x2, 0x777
  CHECK x4, 14

  TEST 21                        # a CSR result decides a branch
  csrrs x2, mscratch, x0
  li    x3, 14
  bne   x2, x3, fail
  csrrs x2, mscratch, x0
  beq   x2, x3, 2f
  j     fail
2:

  # ================= Part C: the counters ========================================

  TEST 22                        # mcycle counts every clock cycle
  csrrs x1, mcycle, x0
  csrrs x2, mcycle, x0           # one cycle later
  sub   x3, x2, x1
  CHECK x3, 1

  TEST 23                        # csrrs/csrrc with rs1 = x0 and the immediate forms with 0
  csrrs x1, mcycle, x0           # are pure reads: if they wrote the counter back,
  csrrc x2, mcycle, x0           # it would stop counting for a cycle
  csrrsi x3, mcycle, 0
  csrrci x4, mcycle, 0
  sub   x5, x2, x1
  CHECK x5, 1
  sub   x5, x3, x2
  CHECK x5, 1
  sub   x5, x4, x3
  CHECK x5, 1

  TEST 24                        # mcycle also counts stall cycles (load-use bubble)
  csrrs x1, mcycle, x0
  lw    x5, 0(x0)
  addi  x6, x5, 1                # one bubble
  csrrs x2, mcycle, x0
  sub   x3, x2, x1
  CHECK x3, 4

  TEST 25                        # mcycle is writable
  li    x1, 1000
  csrrw x0, mcycle, x1
  csrrs x2, mcycle, x0           # 1000, or 1001 if your counter also counted that cycle
  CHECKRANGE x2, 1000, 1001

  TEST 26                        # mcycleh: the high half, writable
  li    x1, -16                  # 0xFFFFFFF0: 16 cycles before the low half wraps
  csrrw x0, mcycle, x1
  csrrwi x0, mcycleh, 5
  csrrs x2, mcycleh, x0
  CHECK x2, 5

  TEST 27                        # the low half carries into the high half
  NOPS
  NOPS
  NOPS
  NOPS                           # well past the wrap
  csrrs x2, mcycleh, x0
  csrrs x3, mcycle, x0
  CHECK x2, 6
  CHECKRANGE x3, 1, 63

  TEST 28                        # cycle (0xC00) and cycleh (0xC80) read the same counter
  csrrs x1, mcycle, x0
  rdcycle x2                     # csrrs x2, cycle, x0
  sub   x3, x2, x1
  CHECK x3, 1
  csrrs x1, mcycleh, x0
  rdcycleh x2
  CHECK x2, 6
  CHECK x1, 6

  TEST 29                        # minstret counts instructions; no bubbles here
  nop
  nop
  csrrs x1, minstret, x0
  nop
  nop
  csrrs x2, minstret, x0         # csrrs, nop, nop: 3 instructions
  sub   x3, x2, x1
  CHECK x3, 3

  TEST 30                        # ... but not the bubble of a load-use stall
  nop
  nop
  csrrs x1, minstret, x0
  lw    x5, 0(x0)
  addi  x6, x5, 1                # one bubble (that's 6 cycles, but 5 instructions)
  nop
  nop
  csrrs x2, minstret, x0
  sub   x3, x2, x1
  CHECK x3, 5

  TEST 31                        # ... nor the instructions flushed behind a taken jump
  nop
  nop
  csrrs x1, minstret, x0
  j     3f
  nop                            # flushed
  nop                            # flushed
3:
  nop
  nop
  nop
  csrrs x2, minstret, x0         # csrrs, j, nop, nop, nop: 5 instructions in 7 cycles
  sub   x3, x2, x1
  CHECK x3, 5

  TEST 32                        # a divide counts once, however long it stalls
  li    x4, 1000
  li    x5, 7
  nop
  nop
  csrrs x1, minstret, x0
  div   x6, x4, x5
  nop
  nop
  csrrs x2, minstret, x0         # csrrs, div, nop, nop: 4 instructions
  sub   x3, x2, x1
  CHECK x3, 4

  TEST 33                        # minstret and minstreth are writable, with a carry
  csrrwi x0, minstreth, 0
  li    x1, -4                   # 4 instructions before the low half wraps
  csrrw x0, minstret, x1
  NOPS
  NOPS
  csrrs x2, minstreth, x0
  CHECK x2, 1

  TEST 34                        # instret (0xC02) and instreth (0xC82) read the same counter
  nop
  nop
  csrrs x1, minstret, x0
  rdinstret x2
  sub   x3, x2, x1
  CHECK x3, 1
  rdinstreth x2
  CHECK x2, 1

  TEST 35                        # writing one half of minstret leaves the other half alone
  li    x1, 1000
  csrw  minstret, x1             # low half = 1000
  csrrwi x0, minstreth, 7        # high half = 7: the low half must keep counting from 1000
  csrr  x2, minstreth
  csrr  x3, minstret
  CHECK x2, 7
  CHECKRANGE x3, 1000, 1010
  li    x1, 2000
  csrw  minstret, x1             # low half = 2000: the high half must stay 7
  csrr  x2, minstreth
  CHECK x2, 7

pass:
  li    x31, 1
done:
  j     done

fail:
  li    x31, 2
  j     done
