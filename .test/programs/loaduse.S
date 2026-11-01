# loaduse.S - step 5 (load-use stall) test.
#
# A load's data exists only at the END of its MEM stage. If the very next
# instruction uses it, forwarding alone is too late: the pipeline must stall
# one cycle (freeze PC and IF/ID, put a bubble into ID/EX), then forward the
# loaded value from WB.
#
# Every load below is followed IMMEDIATELY by an instruction that uses it.
# Branches/jumps still have 2 nops after them (flushing is step 6).
#
# mem[0] holds a non-zero value the whole time: a bubble whose control
# signals were NOT cleared would store 0 to address 0 and destroy it.

.macro S2
  nop
  nop
.endm

.globl _start
_start:
  # ---- set up memory ----
  addi  x1, x0, 64          # base address
  addi  x2, x0, 21
  sw    x2, 0(x1)           # mem[64] = 21
  addi  x3, x0, -7
  sw    x3, 4(x1)           # mem[68] = -7
  addi  x4, x0, 68
  sw    x4, 8(x1)           # mem[72] = 68 (an address!)
  addi  x5, x0, 0x5A
  sw    x5, 0(x0)           # mem[0] = 0x5A  (canary, must survive)
  S2

  # ---- load, then use as first source (rs1) ----
  lw    x6, 0(x1)           # x6 = 21
  addi  x7, x6, 1           # x7 = 22      stall + forward
  # ---- load, then use as second source (rs2) ----
  lw    x8, 4(x1)           # x8 = -7
  add   x9, x7, x8          # x9 = 15
  # ---- load, then use as BOTH sources ----
  lw    x10, 0(x1)
  add   x11, x10, x10       # x11 = 42
  # ---- load, then store the loaded value (store data) ----
  lw    x12, 4(x1)
  sw    x12, 12(x1)         # mem[76] = -7
  # ---- load, then use as an address (pointer chasing) ----
  lw    x13, 8(x1)          # x13 = 68
  lw    x14, 0(x13)         # x14 = mem[68] = -7
  add   x15, x14, x2        # x15 = 14     (second load-use in a row)
  # ---- byte and half loads ----
  lbu   x16, 0(x1)
  slli  x17, x16, 4         # x17 = 21 << 4 = 336
  lh    x18, 4(x1)
  sub   x19, x0, x18        # x19 = 7
  # ---- a load NOT followed by a use (no stall needed) ----
  lw    x20, 0(x1)
  addi  x21, x0, 3
  add   x22, x20, x21       # x22 = 24 (x20 from WB, x21 from MEM)
  # ---- load into x0, then "use" x0: must still read 0 ----
  lw    x0, 0(x1)
  add   x23, x0, x2         # x23 = 21
  S2

  # ---- load-use into a branch ----
  lw    x24, 0(x1)          # x24 = 21
  beq   x24, x2, 1f         # taken (21 == 21)
  S2
  addi  x25, x0, 1000       # skipped
  S2
1:nop
  # ---- load-use into jalr (jump through a loaded address) ----
  auipc x26, 0
  S2
  addi  x26, x26, 40        # address of "2:" (10 words after the auipc)
  sw    x26, 16(x1)
  lw    x27, 16(x1)
  jalr  x0, 0(x27)          # stall + forward the loaded target
  S2
  addi  x25, x0, 2000       # skipped
  S2
2:nop
  addi  x25, x25, 31        # x25 = 31 when everything worked
  sw    x25, 20(x1)
  S2
halt:
  j     halt
  S2
