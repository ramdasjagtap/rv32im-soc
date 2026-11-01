# branches.S - step 6 (flush) test.
#
# Branches and jumps WITHOUT nops after them. When a branch/jump is taken
# (decided in EX), the 2 instructions fetched behind it are WRONG and must be
# flushed (IF/ID and ID/EX cleared). Every "wrong" instruction below adds
# 1000 to x29 or similar, so if it is not flushed the result changes.
#
# Expected: x29 = 63 (1+2+4+8+16+32), x3 = 55, x5 = 1, x8 = 1.

.globl _start
_start:
  addi  x1, x0, 5
  addi  x2, x0, -3
  addi  x29, x0, 0

  # ---- all six branch types, taken and not taken ----
  beq   x1, x1, 1f          # taken
  addi  x29, x29, 1000      # wrong path: must be flushed
  addi  x29, x29, 1000      # wrong path: must be flushed
1:addi  x29, x29, 1
  beq   x1, x2, 1f          # not taken: next instructions are RIGHT
  addi  x29, x29, 2
1:bne   x1, x2, 1f          # taken
  addi  x29, x29, 1000
  addi  x29, x29, 1000
1:blt   x2, x1, 1f          # taken (-3 < 5)
  addi  x29, x29, 1000
  addi  x29, x29, 1000
1:bge   x2, x1, 1f          # not taken
  addi  x29, x29, 4
1:bltu  x1, x2, 1f          # taken (5 < 0xfffffffd unsigned)
  addi  x29, x29, 1000
  addi  x29, x29, 1000
1:bgeu  x2, x1, 1f          # taken
  addi  x29, x29, 1000
  addi  x29, x29, 1000
1:nop

  # ---- a loop: sum 10+9+...+1 (backward branch, operand forwarded) ----
  addi  x3, x0, 0
  addi  x4, x0, 10
loop:
  add   x3, x3, x4
  addi  x4, x4, -1
  bne   x4, x0, loop        # taken 9 times, x4 forwarded from MEM
  addi  x29, x29, 8         # runs once, after the loop

  # ---- a branch right behind a taken branch (wrong path) ----
  beq   x0, x0, 2f          # taken
  beq   x0, x0, bad         # wrong path: must be flushed before it can jump
  addi  x29, x29, 1000
2:addi  x29, x29, 16

  # ---- call and return: jal and jalr ----
  addi  x5, x0, 0
  jal   x1, func            # call
  addi  x5, x5, 1           # runs ONCE, after the return (not also as wrong path)
  j     3f
  addi  x29, x29, 1000      # wrong path behind j
  addi  x29, x29, 1000
func:
  addi  x6, x1, 0           # the return address, used right away
  jalr  x0, 0(x1)           # return
  addi  x29, x29, 1000      # wrong path behind jalr
  addi  x29, x29, 1000
3:nop

  # ---- load-use into a branch (stall AND flush) ----
  addi  x7, x0, 64
  addi  x9, x0, 7
  sw    x9, 0(x7)
  lw    x10, 0(x7)
  beq   x10, x9, 4f         # stall 1 cycle, then taken
  addi  x29, x29, 1000
  addi  x29, x29, 1000
4:addi  x29, x29, 32
  addi  x8, x0, 1
  sw    x29, 4(x7)
halt:
  j     halt
  nop
  nop

bad:
  addi  x29, x29, 2000      # only reached if a wrong-path branch was not flushed
  j     halt
