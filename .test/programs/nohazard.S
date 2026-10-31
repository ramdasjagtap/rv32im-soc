# nohazard.S - every RV32I instruction type, with NO pipeline hazards.
#
# S = three nops. One follows every instruction, and every jump/branch target
# starts with a nop. So:
#   * a value is never read until its producer is 4 instructions ahead
#     (enough for a 5-stage pipeline with no forwarding and a posedge
#     register file), and
#   * the 2 instructions fetched after a taken branch/jump are always nops.
# A pipeline with NO hazard unit must therefore give exactly the same final
# registers and memory as the single-cycle CPU.
#
# Expected: x29 = 31 (1+2+4+8+16) if every branch and the call/return work.

.macro S
  nop
  nop
  nop
.endm

.globl _start
_start:
  # ---------- upper immediates, I-type and R-type ALU ----------
  lui   x1, 0x12345
  S
  addi  x1, x1, 0x678       # x1 = 0x12345678
  S
  auipc x2, 0               # x2 = address of this instruction
  S
  addi  x3, x0, -5
  S
  addi  x4, x0, 7
  S
  add   x5, x3, x4
  S
  sub   x6, x3, x4
  S
  and   x7, x1, x4
  S
  or    x8, x1, x3
  S
  xor   x9, x1, x4
  S
  slt   x10, x3, x4
  S
  sltu  x11, x3, x4
  S
  sll   x12, x4, x4
  S
  srl   x13, x3, x4
  S
  sra   x14, x3, x4
  S
  slti  x15, x3, 0
  S
  sltiu x16, x4, 8
  S
  xori  x17, x1, -1
  S
  ori   x18, x4, 0x100
  S
  andi  x19, x1, 0xff
  S
  slli  x20, x4, 28
  S
  srli  x21, x3, 4
  S
  srai  x22, x3, 1
  S

  # ---------- stores and loads (word, half, byte) ----------
  addi  x23, x0, 64         # base address
  S
  sw    x1, 0(x23)
  S
  sh    x3, 4(x23)
  S
  sb    x4, 7(x23)
  S
  lw    x24, 0(x23)
  S
  lh    x25, 4(x23)
  S
  lhu   x26, 4(x23)
  S
  lb    x27, 7(x23)
  S
  lbu   x28, 0(x23)
  S

  # ---------- branches: a taken branch skips "+1000" ----------
  addi  x29, x0, 0
  S
  beq   x4, x4, 1f          # taken
  S
  addi  x29, x29, 1000
  S
1:nop
  addi  x29, x29, 1
  S
  bne   x4, x4, 1f          # not taken
  S
  addi  x29, x29, 2
  S
1:nop
  blt   x3, x4, 1f          # taken (-5 < 7)
  S
  addi  x29, x29, 1000
  S
1:nop
  bge   x3, x4, 1f          # not taken
  S
  addi  x29, x29, 4
  S
1:nop
  bltu  x4, x3, 1f          # taken (7 < 0xfffffffb unsigned)
  S
  addi  x29, x29, 1000
  S
1:nop
  bgeu  x4, x3, 1f          # not taken
  S
  addi  x29, x29, 8
  S
1:nop

  # ---------- jal / jalr: call and return ----------
  jal   x30, func
  S
  addi  x29, x29, 16        # runs after the return
  S
  j     done
  S
func:
  nop
  addi  x31, x30, 0         # x31 = return address
  S
  jalr  x0, 0(x30)          # return
  S
done:
  nop
  sw    x29, 8(x23)
  S
halt:
  j     halt
  S
