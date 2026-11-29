# precise.S - self-checking test of precise traps in the pipeline (step 9c).
#
#   x30 = number of the test that is running
#   x31 = 1 when every test passed, 2 when a test failed (x30 tells which)
# Run it with .test/run_precise.sh (make test-precise).
#
# test-trap checked each trap on its own, with quiet neighbours. Here every trap has a
# difficult neighbour: a taken branch or jump, a load-use stall, a divide, a CSR write,
# another trap. A trap is precise when
#   - every instruction before it finishes (registers, memory),
#   - no instruction after it has any effect,
#   - mepc and mcause are right,
#   - and the trapping instruction itself does not retire (minstret).
#
# The handler records: x24 = how many times it ran, x25 = mepc, x26 = mcause.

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
  li    x24, 0
.endm

.globl _start
_start:
  li    x31, 0
  la    x1, handler
  csrw  mtvec, x1
  li    x1, 0x5A
  sw    x1, 0(x0)                # memory word 0 holds 0x5A for the loads below

  # ---------------- branches and jumps ----------------

  TEST 1                         # trapping instructions behind a taken branch never trap
  beq   x0, x0, 1f
  ecall                          # in D when the branch is in EX: flushed
  ebreak                         # in F: flushed
1:
  CHECK x24, 0

  TEST 2                         # illegal words behind a jump never trap
  j     2f
  .word 0x00000000
  .word 0xFFFFFFFF
2:
  CHECK x24, 0

  TEST 3                         # mret behind a taken branch never jumps
  la    x1, fail
  csrw  mepc, x1                 # if this mret ran, it would land in fail
  beq   x0, x0, 3f
  mret
  nop
3:
  CHECK x24, 0

  TEST 4                         # jal straight into an ecall: mepc = the jump target
  jal   x1, target_ecall
  CHECK x24, 1
  la    x2, target_ecall
  CHECKREG x25, x2

  TEST 5                         # jalr straight into an illegal word
  la    x2, target_illegal
  jalr  x1, 0(x2)
  CHECK x24, 1
  CHECK x26, 2
  CHECKREG x25, x2

  TEST 6                         # the instruction behind an ecall has no effect
  la    x1, handler_skip2        # this handler returns to mepc + 8: the instruction
  csrw  mtvec, x1                # right behind the ecall is skipped for good
  li    x7, 0
  ecall
  addi  x7, x7, 1                # in D when the ecall traps: flushed, then skipped
  CHECK x7, 0
  ecall
  beq   x0, x0, fail             # a taken branch in D: flushed, then skipped
  CHECK x24, 2

  # ---------------- loads and stalls ----------------

  TEST 7                         # trap right after a load-use stall: older results are kept
  la    x1, handler
  csrw  mtvec, x1
  li    x6, 0
  lw    x5, 0(x0)
  addi  x6, x5, 1                # waits one cycle for the load
p7:
  ecall
  CHECK x6, 0x5B
  CHECK x24, 1
  la    x2, p7
  CHECKREG x25, x2

  TEST 8                         # a load in MEM when the trap is in EX still writes its register
  li    x5, 0
  lw    x5, 0(x0)
  ecall
  CHECK x5, 0x5A

  TEST 9                         # a load right behind the trap never writes its register
  la    x1, handler_skip2
  csrw  mtvec, x1
  li    x5, 0
  ecall
  lw    x5, 0(x0)                # flushed, then skipped (handler_skip2)
  CHECK x5, 0

  TEST 10                        # a bad CSR access right after a load-use stall
  la    x1, handler
  csrw  mtvec, x1
  lw    x5, 0(x0)
p10:
  csrw  0x7C0, x5                # waits for the load, then traps (no CSR at 0x7C0)
  CHECK x24, 1
  CHECK x26, 2
  la    x2, p10
  CHECKREG x25, x2

  # ---------------- the divider ----------------

  TEST 11                        # trap right after a divide: the divide finishes first
  li    x1, 100
  li    x2, 7
  li    x5, 0
  div   x5, x1, x2               # the ecall waits in decode while the divider works
p11:
  ecall
  CHECK x5, 14
  CHECK x24, 1
  la    x2, p11
  CHECKREG x25, x2

  TEST 12                        # a divide right behind the trap never runs
  la    x1, handler_skip2
  csrw  mtvec, x1
  li    x1, 100
  li    x2, 7
  li    x7, 0
  ecall
  div   x7, x1, x2               # flushed, then skipped (handler_skip2)
  CHECK x7, 0
  div   x7, x1, x2               # and the divider still works afterwards
  CHECK x7, 14
  la    x1, handler              # back to the normal handler
  csrw  mtvec, x1

  # ---------------- CSRs and traps together ----------------

  TEST 13                        # a CSR write right before the trap is already in effect
  la    x1, handler2
  csrw  mtvec, x1
  ecall                          # must go to handler2, the new mtvec
  la    x1, handler
  csrw  mtvec, x1
  CHECK x24, 0x20                # handler2 adds 0x20, handler adds 1

  TEST 14                        # two traps in a row: ecall, then ebreak
  ecall
p14:
  ebreak                         # in D when the ecall traps: flushed, then runs after mret
  CHECK x24, 2
  CHECK x26, 3
  la    x2, p14
  CHECKREG x25, x2

  TEST 15                        # the trapping instruction does not retire; mret does
  la    x1, handler_short
  csrw  mtvec, x1
  nop
  nop
  csrr  x10, minstret
  ecall                          # not counted
  nop                            # (handler_short: 4 instructions, all counted)
  nop
  csrr  x11, minstret            # csrr + 4 handler instructions + 2 nops = 7
  sub   x12, x11, x10
  la    x1, handler
  csrw  mtvec, x1
  CHECK x12, 7

pass:
  li    x31, 1
done:
  j     done

fail:
  li    x31, 2
  j     done

target_ecall:
  ecall
  jalr  x0, 0(x1)                # back to after the jal

target_illegal:
  .word 0x00000000
  jalr  x0, 0(x1)

# ---- the normal handler: records, skips the trapping instruction, mret ----
handler:
  csrr  x25, mepc
  csrr  x26, mcause
  addi  x24, x24, 1
  addi  x19, x25, 4
  csrw  mepc, x19
  mret
  j     fail
  j     fail

# ---- like handler, but returns to mepc + 8: the instruction behind the trap is skipped ----
handler_skip2:
  csrr  x25, mepc
  csrr  x26, mcause
  addi  x24, x24, 1
  addi  x19, x25, 8
  csrw  mepc, x19
  mret

# ---- a second handler, to check that a fresh mtvec is used ----
handler2:
  csrr  x25, mepc
  addi  x24, x24, 0x20
  addi  x19, x25, 4
  csrw  mepc, x19
  mret

# ---- the shortest handler: exactly 4 instructions ----
handler_short:
  csrr  x19, mepc
  addi  x19, x19, 4
  csrw  mepc, x19
  mret
