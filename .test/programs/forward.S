# forward.S - step 4 (forwarding) test.
#
# Results are used RIGHT AWAY by the next instruction (distance 1, needs
# forwarding from the MEM stage) or one instruction later (distance 2,
# needs forwarding from the WB stage). No nops between them.
#
# Still avoided here (later steps):
#   * a load followed IMMEDIATELY by a use       -> step 5 (stall)
#   * branches/jumps without 2 nops after them   -> step 6 (flush)
#   * lui/auipc results used immediately         -> fwdupper.S
#
# S2 = two nops (the distance the step-3 register file can handle alone).

.macro S2
  nop
  nop
.endm

.globl _start
_start:
  # ---- distance 1: forward from MEM (ALUResultM) ----
  addi  x1, x0, 10          # x1 = 10
  addi  x2, x1, 5           # x2 = 15   uses x1 from MEM
  add   x3, x2, x1          # x3 = 25   x2 from MEM, x1 from WB
  sub   x4, x3, x2          # x4 = 10   x3 from MEM, x2 from WB
  and   x5, x4, x3          # both sources forwarded
  or    x6, x5, x5          # same register on both inputs
  xor   x7, x6, x1
  slli  x8, x7, 3
  srai  x9, x8, 1

  # ---- distance 2: forward from WB (ResultW) ----
  addi  x10, x0, 7
  addi  x11, x0, 3
  add   x12, x10, x11       # x10 from WB, x11 from MEM
  S2

  # ---- MEM must win over WB when both write the same register ----
  addi  x13, x0, 1          # x13 = 1   (will be in WB)
  addi  x13, x0, 2          # x13 = 2   (will be in MEM)  <- newest
  add   x14, x13, x0        # must read 2, not 1
  S2

  # ---- writes to x0 must never be forwarded ----
  addi  x0, x0, 99          # tries to write x0 (ignored)
  add   x15, x0, x0         # must read 0, not 99
  addi  x0, x0, 55
  nop
  add   x16, x0, x0         # must read 0 (from WB side)
  S2

  # ---- store data and store address forwarded ----
  addi  x17, x0, 64         # base address
  addi  x18, x0, 0x123      # store data
  sw    x18, 0(x17)         # data from MEM, address from WB
  addi  x19, x17, 4
  sw    x19, 0(x19)         # address AND data from MEM (same register)
  addi  x20, x0, -1
  sh    x20, 8(x17)         # half store of a forwarded value
  S2

  # ---- load result forwarded from WB (one nop after the load) ----
  lw    x21, 0(x17)
  nop                       # (no nop here = load-use = step 5)
  addi  x22, x21, 1         # x21 from WB (ReadDataW)
  lw    x23, 4(x17)
  nop
  sw    x23, 12(x17)        # loaded value forwarded as store data
  S2

  # ---- branch operands forwarded ----
  addi  x24, x0, 5
  addi  x25, x0, 5
  beq   x24, x25, 1f        # both operands forwarded (MEM and WB), taken
  S2
  addi  x26, x0, 1000       # skipped
  S2
1:nop
  addi  x26, x26, 1         # x26 = 1
  addi  x27, x0, 3
  bne   x26, x27, 2f        # x27 from MEM, taken
  S2
  addi  x26, x0, 1000       # skipped
  S2
2:nop

  # ---- jalr base register forwarded ----
  auipc x28, 0              # x28 = address of this auipc
  S2
  addi  x28, x28, 40        # x28 = address of "3:" below (10 words after the auipc)
  jalr  x0, 0(x28)          # base forwarded from MEM
  S2
  addi  x26, x0, 1000       # skipped
  S2
3:nop
  addi  x29, x26, 30        # x29 = 31 when everything worked
  sw    x29, 16(x17)
  S2
halt:
  j     halt
  S2
