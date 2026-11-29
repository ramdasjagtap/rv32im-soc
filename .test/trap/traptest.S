# traptest.S - self-checking test of traps, ecall/ebreak/mret and illegal instructions (step 9b).
#
#   x30 = number of the test that is running
#   x31 = 1 when every test passed, 2 when a test failed (x30 tells which)
# At the end the program loops at `done`. Run it with .test/run_trap.sh (make test-trap).
#
# The tests come in the order you build 9b, one small step at a time:
#   9b-1, tests 1-5:   mtvec, mepc, mcause, mstatus as plain read/write CSRs
#   9b-2, tests 6-9:   ecall traps: PC <- mtvec, mepc, mcause, flushes
#                      (the handler returns with a jump, so mret is not needed yet)
#   9b-3, tests 10-12: mret: PC <- mepc, and the instructions behind it are flushed
#   9b-4, tests 13-15: mstatus.MIE / MPIE on trap entry and on mret
#   9b-5, tests 16-21: ebreak, illegal instructions, unknown CSRs, read-only CSRs, mtval
#
# The handlers record what they saw:
#   x24 = how many times a handler ran   x25 = mepc   x26 = mcause   x27 = mstatus
# Every check is written so that an X (unknown) value fails.

.macro CHECK reg, val          # if (reg != val) goto fail
  li    x29, \val
  beq   \reg, x29, 99f
  j     fail
99:
.endm

.macro CHECKREG a, b           # if (a != b) goto fail
  beq   \a, \b, 99f
  j     fail
99:
.endm

.macro TEST n
  li    x30, \n
.endm

.globl _start
_start:
  li    x31, 0
  li    x24, 0

  # ================= 9b-1: the new CSRs as plain registers =======================

  TEST 1                         # mtvec: read and write
  li    x1, 0x100
  csrw  mtvec, x1
  csrr  x2, mtvec
  CHECK x2, 0x100

  TEST 2                         # mepc: read and write
  li    x1, 0x1234
  csrw  mepc, x1
  csrr  x2, mepc
  CHECK x2, 0x1234

  TEST 3                         # mcause: read and write
  li    x1, 11
  csrw  mcause, x1
  csrr  x2, mcause
  CHECK x2, 11

  TEST 4                         # mstatus.MIE (bit 3): set and clear
  csrsi mstatus, 8
  csrr  x2, mstatus
  andi  x2, x2, 0x88             # look only at MIE (bit 3) and MPIE (bit 7)
  CHECK x2, 0x08
  csrci mstatus, 8
  csrr  x2, mstatus
  andi  x2, x2, 0x88
  CHECK x2, 0

  TEST 5                         # mstatus.MPIE (bit 7): set and clear
  li    x1, 0x80
  csrs  mstatus, x1
  csrr  x2, mstatus
  andi  x2, x2, 0x88
  CHECK x2, 0x80
  csrc  mstatus, x1
  csrr  x2, mstatus
  andi  x2, x2, 0x88
  CHECK x2, 0

  # ================= 9b-2: ecall traps (no mret yet) =============================

  la    x1, handler_jump         # this handler returns with "jr x23", not mret
  csrw  mtvec, x1
  li    x24, 0
  li    x22, 0
  sw    x0, 8(x0)
  sw    x0, 12(x0)

  TEST 6                         # ecall jumps to mtvec; the 2 instructions behind it are flushed
  la    x23, 1f                  # where handler_jump returns to
ecall_6:
  ecall
  li    x24, 99                  # in D when the ecall is in EX: must be flushed
  li    x22, 99                  # in F: must be flushed
1:
  CHECK x24, 1                   # the handler ran exactly once
  CHECK x22, 0

  TEST 7                         # mepc = the address of the ecall itself (not +4)
  la    x1, ecall_6
  CHECKREG x25, x1

  TEST 8                         # mcause = 11 (ecall from machine mode)
  CHECK x26, 11

  TEST 9                         # older instructions finish, younger ones don't
  li    x9, 0x5A
  la    x23, 2f
  addi  x21, x0, 0x21            # in W when the ecall is in EX: must finish
  sw    x9, 8(x0)                # in M: this store must happen
  ecall
  sw    x9, 12(x0)               # in D: this store must NOT happen
  addi  x22, x0, 0x22            # in F: must not happen
2:
  CHECK x21, 0x21
  lw    x2, 8(x0)
  CHECK x2, 0x5A
  lw    x2, 12(x0)
  CHECK x2, 0
  CHECK x22, 0

  # ================= 9b-3: mret ==================================================

  TEST 10                        # mret jumps to mepc (no trap needed for this)
  la    x1, 3f
  csrw  mepc, x1
  mret
  j     fail                     # mret did not jump
  j     fail
3:

  la    x1, handler              # from now on: the normal handler, which ends in mret
  csrw  mtvec, x1
  li    x24, 0
  li    x20, 0

  TEST 11                        # ecall -> handler -> mret back to the instruction after the ecall
ecall_11:
  ecall
  CHECK x24, 1
  la    x1, ecall_11
  CHECKREG x25, x1

  TEST 12                        # the 2 instructions behind mret are flushed
  CHECK x20, 0                   # the handler puts "li x20, 0x99" right after its mret

  # ================= 9b-4: mstatus on trap entry and mret ========================

  TEST 13                        # entry with MIE = 1: MPIE <- 1, MIE <- 0
  csrwi mstatus, 8               # MIE = 1, MPIE = 0
  ecall
  andi  x2, x27, 0x88            # mstatus as the handler saw it
  CHECK x2, 0x80

  TEST 14                        # mret: MIE <- MPIE (1), MPIE <- 1
  csrr  x2, mstatus
  andi  x2, x2, 0x88
  CHECK x2, 0x88

  TEST 15                        # entry and mret with MIE = 0: interrupts stay off
  csrwi mstatus, 0
  ecall
  andi  x2, x27, 0x88
  CHECK x2, 0x00                 # in the handler: MPIE = 0, MIE = 0
  csrr  x2, mstatus
  andi  x2, x2, 0x88
  CHECK x2, 0x80                 # after mret: MIE = MPIE = 0, MPIE = 1

  # ================= 9b-5: ebreak and illegal instructions =======================

  TEST 16                        # ebreak: mcause = 3, mepc = its address
  li    x24, 0
ebreak_16:
  ebreak
  CHECK x24, 1
  CHECK x26, 3
  la    x1, ebreak_16
  CHECKREG x25, x1

  TEST 17                        # the all-zero word is illegal: mcause = 2
  li    x24, 0
zero_17:
  .word 0x00000000
  CHECK x24, 1
  CHECK x26, 2
  la    x1, zero_17
  CHECKREG x25, x1

  TEST 18                        # an unknown opcode (1111111) is illegal
  li    x24, 0
  .word 0xFFFFFFFF
  CHECK x24, 1
  CHECK x26, 2

  TEST 19                        # a CSR that does not exist is illegal, and rd is not written
  li    x24, 0
  li    x8, 0x88
  csrr  x8, 0x7C0                # no CSR at 0x7C0
  CHECK x24, 1
  CHECK x26, 2
  CHECK x8, 0x88

  TEST 20                        # writing a read-only CSR (0xC__) is illegal; reading it is fine
  li    x24, 0
  li    x8, 0x88
  li    x9, 5
  rdcycle x2                     # a read: must NOT trap
  CHECK x24, 0
  csrrw x8, cycle, x9            # a write: must trap, and x8 must not change
  CHECK x24, 1
  CHECK x26, 2
  CHECK x8, 0x88

  TEST 21                        # mtval exists and reads 0
  li    x24, 0
  li    x2, 0x77
  csrr  x2, mtval
  CHECK x24, 0
  CHECK x2, 0

pass:
  li    x31, 1
done:
  j     done

fail:
  li    x31, 2
  j     done

# ---- handler for 9b-2: records what it saw and jumps back to x23 (no mret) ----
handler_jump:
  csrr  x25, mepc
  csrr  x26, mcause
  csrr  x27, mstatus
  addi  x24, x24, 1
  jalr  x0, 0(x23)

# ---- the normal handler: records, skips the trapping instruction, mret ----
handler:
  csrr  x25, mepc
  csrr  x26, mcause
  csrr  x27, mstatus
  addi  x24, x24, 1
  addi  x19, x25, 4              # continue after the instruction that trapped
  csrw  mepc, x19
  mret
  li    x20, 0x99                # in D when mret is in EX: must be flushed
  j     fail                     # in F: must be flushed (and means mret did not jump)
