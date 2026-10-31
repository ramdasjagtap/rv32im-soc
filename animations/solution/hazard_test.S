.globl _start
_start:
  lui   x1, 0x12345
  addi  x2, x1, 0x678      # lui -> use      (needs FwdM = ImmExtM)
  auipc x3, 0
  addi  x4, x3, 4          # auipc -> use    (FwdM = PCTargetM)
  jal   x5, next
next:
  addi  x6, x5, 0          # jal -> use      (FwdM = PCPlus4M)
  addi  x7, x0, 100
  sw    x7, 0(x0)          # store data forwarded
  lw    x8, 0(x0)
  add   x9, x8, x8         # load-use stall
  lw    x10, 0(x0)
  sw    x10, 4(x0)         # load -> store data
  lw    x11, 4(x0)
  addi  x12, x0, 1
  addi  x12, x12, 1        # back-to-back
  addi  x13, x12, 0        # MEM beats WB
  sb    x7, 8(x0)
  lbu   x14, 8(x0)
  lh    x19, 8(x0)
  auipc x15, 0
  addi  x15, x15, 16
  jalr  x16, 0(x15)        # jalr with forwarded rs1
  addi  x17, x0, 99        # must be skipped
  addi  x18, x16, 0        # uses jalr link
  addi  x20, x0, 5
  beq   x20, x20, taken
  addi  x21, x0, 77        # flushed
taken:
  bne   x20, x20, taken    # not taken
  addi  x22, x20, 1
halt:
  beq   x0, x0, halt
