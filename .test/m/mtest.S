# mtest.S - self-checking test of the M extension inside the pipeline (step 7b).
#
# The single-cycle reference CPU has no M extension, so this program checks
# itself: every test computes a value and compares it with the right answer.
#   x30 = number of the test that is running
#   x31 = 1 when every test passed, 2 when a test failed (x30 tells which)
# At the end the program loops at `done`. Run it with .test/run_m.sh (make test-m).
#
# Tests 1-17: each operation and its corner cases (lessons 2, 5 and 8).
# Tests 18-29: the pipeline around M instructions (lesson 7): forwarding into and
# out of mul/div, a load-use stall in front of a mul, a mul result stored to
# memory, a div result used by a branch, M instructions flushed behind a taken
# branch, rd = x0, back-to-back divides, and sub/sra (funct7 = 0100000).

.macro CHECK reg, val          # if (reg != val) goto fail
  li    x29, \val
  bne   \reg, x29, fail
.endm

.macro TEST n
  li    x30, \n
.endm

.globl _start
_start:
  li    x31, 0

  # ---------------- the eight operations, corner cases ----------------
  TEST 1
  li    x1, 6
  li    x2, 7
  mul   x3, x1, x2
  CHECK x3, 42
  TEST 2
  li    x1, -1
  li    x2, 2
  mul   x3, x1, x2
  CHECK x3, 0xFFFFFFFE
  TEST 3
  mulh  x3, x1, x2               # -1 * 2 = -2: high half all ones
  CHECK x3, 0xFFFFFFFF
  TEST 4
  mulhsu x3, x1, x2
  CHECK x3, 0xFFFFFFFF
  TEST 5
  mulhu x3, x1, x2               # 4294967295 * 2: high half = 1
  CHECK x3, 1
  TEST 6
  li    x1, 0x80000000
  mulh  x3, x1, x1               # most negative squared
  CHECK x3, 0x40000000
  TEST 7
  li    x1, -1
  mulhu x3, x1, x1               # largest unsigned squared
  CHECK x3, 0xFFFFFFFE
  TEST 8
  li    x1, 7
  li    x2, -2
  div   x3, x1, x2               # rounds toward zero: -3
  CHECK x3, 0xFFFFFFFD
  TEST 9
  li    x1, -7
  li    x2, 2
  rem   x3, x1, x2               # sign of the dividend: -1
  CHECK x3, 0xFFFFFFFF
  TEST 10
  li    x1, 147
  li    x2, 11
  divu  x3, x1, x2
  CHECK x3, 13
  TEST 11
  remu  x3, x1, x2
  CHECK x3, 4
  TEST 12
  li    x1, 5
  div   x3, x1, x0               # divide by zero: -1
  CHECK x3, 0xFFFFFFFF
  TEST 13
  divu  x3, x1, x0
  CHECK x3, 0xFFFFFFFF
  TEST 14
  li    x1, -5
  rem   x3, x1, x0               # remainder = dividend
  CHECK x3, 0xFFFFFFFB
  TEST 15
  li    x1, 5
  remu  x3, x1, x0
  CHECK x3, 5
  TEST 16
  li    x1, 0x80000000
  li    x2, -1
  div   x3, x1, x2               # overflow: MIN
  CHECK x3, 0x80000000
  TEST 17
  rem   x3, x1, x2               # overflow: 0
  CHECK x3, 0

  # ---------------- the pipeline around M instructions ----------------
  TEST 18                        # operands forwarded from MEM and WB
  li    x1, 3
  add   x4, x1, x1               # x4 = 6
  mul   x5, x4, x1               # x4 from MEM, x1 from WB: 18
  CHECK x5, 18
  TEST 19                        # operand forwarded from WB
  add   x4, x1, x1
  nop
  mul   x5, x4, x4               # 36
  CHECK x5, 36
  TEST 20                        # load-use stall in front of a mul
  li    x6, 40
  li    x7, 9
  sw    x7, 0(x6)
  lw    x8, 0(x6)
  mul   x9, x8, x8               # 81
  CHECK x9, 81
  TEST 21                        # mul result used right away
  mul   x10, x7, x7
  add   x11, x10, x10            # 162
  CHECK x11, 162
  TEST 22                        # mul result as store data
  mul   x12, x7, x1              # 27
  sw    x12, 4(x6)
  lw    x13, 4(x6)
  CHECK x13, 27
  TEST 23                        # div result decides a branch
  li    x14, 100
  li    x15, 7
  li    x17, 14
  div   x16, x14, x15            # 14
  beq   x16, x17, 1f
  j     fail
1:
  TEST 24                        # a chain of M instructions
  li    x21, 9
  mul   x18, x14, x15            # 700
  div   x19, x18, x15            # 100   (x18 from MEM)
  remu  x20, x18, x21            # 700 % 9 = 7 (x18 from WB)
  CHECK x19, 100
  CHECK x20, 7
  TEST 25                        # M instructions behind a taken branch are flushed
  li    x22, 5
  beq   x0, x0, 2f
  mul   x22, x22, x22
  div   x22, x22, x0
2:
  CHECK x22, 5
  TEST 26                        # rd = x0 is never written, and never forwarded
  mul   x0, x14, x15
  add   x23, x0, x14             # must be 100, not 700
  CHECK x23, 100
  CHECK x0, 0
  TEST 27                        # funct7 = 0100000 is not M: sub and sra still work
  li    x24, 10
  li    x25, 3
  sub   x26, x24, x25
  CHECK x26, 7
  li    x27, -16
  sra   x28, x27, x25
  CHECK x28, 0xFFFFFFFE
  TEST 28                        # mulhsu with rs2 = 0xFFFFFFFF (unsigned)
  li    x1, 2
  li    x2, -1
  mulhsu x3, x1, x2              # 2 * 4294967295: high half = 1
  CHECK x3, 1
  TEST 29                        # back-to-back divides, each needing the last
  div   x5, x14, x15             # 100 / 7 = 14
  div   x6, x14, x5              # 100 / 14 = 7
  rem   x7, x14, x6              # 100 % 7 = 2
  CHECK x5, 14
  CHECK x6, 7
  CHECK x7, 2

  li    x31, 1                   # every test passed
  j     done
fail:
  li    x31, 2                   # x30 = the test that failed
done:
  j     done
