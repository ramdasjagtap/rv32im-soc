# irq.S - self-checking test of the timer interrupt in your soc (step 9d-3)
#
# Reports through EXIT (0x1000_0004): 0 = every test passed, n = test n failed.
# Run it with .test/run_irq.sh (make test-irq).
#
#   tests 1-2: the CSRs mie (0x304) and mip (0x344)
#   tests 3-5: masking, and the first interrupt: mcause, mepc, mstatus
#   test 6:    the sweep. A straight-line block of difficult instructions (load-use pairs,
#              mul, CSR swaps, taken/not-taken branches, calls, stores) runs 56 times; each
#              time the alarm is one cycle later, so the interrupt lands on every
#              instruction and every bubble of the block once. Each result must equal the
#              result without interrupts, and each run must take exactly one interrupt.
#   test 7:    the same sweep across two divides whose result overwrites their own source
#              (div t2, t2, t3): an interrupt must never cut a divide in half.
#   tests 8-11: the stress test. A kernel (load-use, mul, div, rem, CSR swaps, branches,
#              calls, ecall) runs twice: once with interrupts off, once while the timer
#              interrupts it about 100 times. Same result; every alarm and ecall counted once.
#
# Registers: main and the blocks use t0-t6, a0-a7, s0, s1, ra. The handler uses only x18-x27:
#   x22 = alarms still to arm   x23 = ecalls seen   x24 = interrupts taken
#   x25 = mepc   x26 = mcause   x27 = mstatus (as the handler saw them)

.equ TIMER,   0x10002000
.equ EXIT,    0x10000004
.equ BUF,     0x00010100
.equ ALARMS,  100
.equ N,       64

.macro EXPECT reg, val, n      # if (reg != val) exit(n)
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.macro NOPS8
  nop
  nop
  nop
  nop
  nop
  nop
  nop
  nop
.endm

.globl _start
_start:
  li    x22, 0
  li    x23, 0
  li    x24, 0
  la    t0, handler
  csrw  mtvec, t0
  li    s0, TIMER

  # ---- 1. mie: reads 0 after reset, MTIE (bit 7) is writable ----
  csrr  t0, mie
  EXPECT t0, 0, 1
  li    t1, 0x80
  csrs  mie, t1
  csrr  t0, mie
  andi  t0, t0, 0x80
  EXPECT t0, 0x80, 1
  csrc  mie, t1

  # ---- 2. mip.MTIP (bit 7) shows the timer's irq line ----
  csrr  t0, mip
  andi  t0, t0, 0x80
  EXPECT t0, 0, 2                # mtimecmp = all ones: nothing pending
  sw    x0, 12(s0)               # mtimecmp = 0: an alarm in the past
  sw    x0, 8(s0)
  nop                            # the store reaches the timer when it leaves MEM;
  nop                            # a CSR read in EX one cycle behind would still be early
  csrr  t0, mip
  andi  t0, t0, 0x80
  EXPECT t0, 0x80, 2             # pending now (but MIE = 0: no interrupt)
  EXPECT x24, 0, 2

  # ---- 3. a pending interrupt waits while it is masked ----
  csrsi mstatus, 8               # MIE = 1, but mie.MTIE = 0
  NOPS8
  EXPECT x24, 0, 3
  csrci mstatus, 8               # MIE = 0, mie.MTIE = 1
  li    t1, 0x80
  csrs  mie, t1
  NOPS8
  EXPECT x24, 0, 3

  # ---- 4. unmask: the interrupt is taken at once ----
enable4:
  csrsi mstatus, 8               # MIE = 1: the next instruction is the victim
  NOPS8
  EXPECT x24, 1, 4
  li    t0, 0x80000007
  EXPECT x26, 0x80000007, 4      # mcause: interrupt bit + 7 (machine timer)
  andi  t0, x27, 0x88
  EXPECT t0, 0x80, 4             # in the handler: MPIE = 1, MIE = 0
  la    t1, enable4
  sub   t0, x25, t1              # mepc - enable4: the victim is one of the next 3
  addi  t0, t0, -4
  li    t1, 9
  bltu  t0, t1, 4f               # mepc in enable4+4 .. enable4+12
  li    a0, 4
  j     exit
4:

  # ---- 5. after mret: MIE is on again, and nothing is pending any more ----
  csrr  t0, mstatus
  andi  t0, t0, 0x88
  EXPECT t0, 0x88, 5
  csrr  t0, mip
  andi  t0, t0, 0x80
  EXPECT t0, 0, 5                # the handler moved mtimecmp away

  csrci mstatus, 8
  li    a6, TIMER
  li    s0, BUF

  # ---- 6. the sweep across block1 ----
  jal   s1, block1               # the reference result, interrupts off
  mv    a3, a1
  li    a4, 0                    # k = 0, 1, 2, ...: how many cycles later the alarm comes
  csrsi mstatus, 8
6:
  mv    a5, x24                  # interrupts so far
  lw    t0, 0(a6)                # mtime
  add   t0, t0, a4
  addi  t0, t0, 6
  sw    t0, 8(a6)                # alarm: low half first (the high half is still all ones),
  sw    x0, 12(a6)               # then the high half 0: armed
  jal   s1, block1
  NOPS8                          # an alarm after the end of the block fires here
  NOPS8
  bne   a1, a3, fail6
  sub   t0, x24, a5
  EXPECT t0, 1, 6                # exactly one interrupt per run
  addi  a4, a4, 1
  li    t0, 56
  blt   a4, t0, 6b

  # ---- 7. the sweep across two divides ----
  csrci mstatus, 8
  jal   s1, block2
  mv    a3, a1
  li    a4, 0
  csrsi mstatus, 8
7:
  mv    a5, x24
  lw    t0, 0(a6)
  add   t0, t0, a4
  addi  t0, t0, 6
  sw    t0, 8(a6)
  sw    x0, 12(a6)
  jal   s1, block2
  NOPS8
  NOPS8
  bne   a1, a3, fail7
  sub   t0, x24, a5
  EXPECT t0, 1, 7
  addi  a4, a4, 2
  li    t0, 90
  blt   a4, t0, 7b
  csrci mstatus, 8

  # ---- 8. the stress test: the kernel with interrupts off... ----
  li    s0, TIMER
  li    x23, 0
  jal   s1, kernel
  mv    a3, a1                   # the reference result
  EXPECT x23, N/16, 9            # the kernel's ecalls work (no interrupts yet)

  # ---- ...and with ALARMS interrupts landing all over it ----
  li    x24, 0
  li    x23, 0
  li    x22, ALARMS
  lw    t0, 0(s0)
  addi  t0, t0, 20
  sw    t0, 8(s0)                # first alarm in 20 cycles: low half first,
  sw    x0, 12(s0)               # then the high half back to 0 (the disarm set it)
  csrsi mstatus, 8
  jal   s1, kernel
  li    t2, 20000                # let the remaining alarms fire
8:
  addi  t2, t2, -1
  beqz  t2, 8f
  bnez  x22, 8b
  NOPS8
8:
  csrci mstatus, 8
  bne   a1, a3, fail8            # same result as without interrupts?
  EXPECT x23, N/16, 9            # every ecall counted once
  EXPECT x24, ALARMS+1, 10       # every alarm taken exactly once
  # ---- 11. disarmed: no interrupt after the last one ----
  csrsi mstatus, 8
  NOPS8
  NOPS8
  csrci mstatus, 8
  EXPECT x24, ALARMS+1, 11

  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done
fail6:
  li    a0, 6
  j     exit
fail7:
  li    a0, 7
  j     exit
fail8:
  li    a0, 8
  j     exit

# ---------------------------------------------------------------------------------
# block1: straight-line difficult instructions, about 50 cycles. Result in a1.
# Called with jal s1, block1. Uses t0-t5, a1, ra, mscratch, BUF (s0).
# ---------------------------------------------------------------------------------
block1:
  li    a1, 0x1234
  csrw  mscratch, x0
  li    t0, 5
  sw    t0, 0(s0)
  lw    t1, 0(s0)
  addi  t1, t1, 1                # load-use
  add   a1, a1, t1
  mul   t2, t1, a1
  xor   a1, a1, t2
  csrrw t3, mscratch, a1         # swap: t3 = 0, mscratch = a1
  add   a1, a1, t3
  csrrw t3, mscratch, t1         # swap: t3 = the old a1
  xor   a1, a1, t3
  beq   x0, x0, 1f               # taken
  addi  a1, a1, 99               # flushed
1:
  jal   ra, bleaf
  bne   x0, x0, 2f               # not taken
  addi  a1, a1, 7
2:
  lui   t4, 0x12
  add   a1, a1, t4
  sw    a1, 4(s0)
  lw    t0, 4(s0)
  add   a1, a1, t0               # load-use
  srai  t1, a1, 3
  sub   a1, a1, t1
  mul   t2, a1, a1
  add   a1, a1, t2
  lw    t0, 0(s0)
  lw    t1, 4(s0)
  add   t2, t0, t1               # load-use on both sources
  xor   a1, a1, t2
  csrrs t3, mscratch, a1         # set bits
  add   a1, a1, t3
  csrr  t3, mscratch
  add   a1, a1, t3
  slti  t0, a1, 0
  add   a1, a1, t0
  jalr  x0, 0(s1)

bleaf:
  lw    t5, 0(s0)
  addi  t5, t5, 2                # load-use
  add   a1, a1, t5
  jalr  x0, 0(ra)

# ---------------------------------------------------------------------------------
# block2: two divides that overwrite their own source. If an interrupt cut a divide
# in half and it ran again, t2 would be divided by 7 three times. Result in a1.
# ---------------------------------------------------------------------------------
block2:
  li    t2, 1000000
  li    t3, 7
  div   t2, t2, t3               # rd = rs1
  div   t2, t2, t3
  rem   t4, t2, t3
  add   a1, t2, t4
  jalr  x0, 0(s1)

# ---------------------------------------------------------------------------------
# kernel: N iterations of difficult instructions. Returns a checksum in a1.
# Called with jal s1, kernel. Uses t0-t5, a1, a2, s0 (restored), ra, mscratch.
# ---------------------------------------------------------------------------------
kernel:
  mv    t5, s0                   # keep the timer base
  li    s0, BUF
  li    a1, 0
  li    a2, 0
  csrw  mscratch, x0
kloop:
  sw    a2, 0(s0)
  lw    t0, 0(s0)
  addi  t1, t0, 3                # load-use
  add   a1, a1, t1
  mul   t2, t1, t1
  xor   a1, a1, t2
  li    t3, 7
  div   t4, t2, t3               # a long divide
  add   a1, a1, t4
  rem   t4, t2, t3               # and another one
  add   a1, a1, t4
  csrrw t4, mscratch, a2         # swap: t4 = the previous a2
  add   a1, a1, t4
  andi  t0, a2, 3
  beqz  t0, kskip                # taken one time in four
  slli  t1, a1, 1
  srli  t0, a1, 31
  or    a1, t1, t0               # rotate left by 1
kskip:
  jal   ra, kleaf
  andi  t0, a2, 15
  bnez  t0, knoecall
  ecall                          # one time in sixteen
knoecall:
  addi  a2, a2, 1
  li    t0, N
  blt   a2, t0, kloop
  mv    s0, t5
  jalr  x0, 0(s1)

kleaf:
  lw    t2, 0(s0)
  addi  t2, t2, 1                # load-use
  sw    t2, 4(s0)
  lw    t3, 4(s0)
  add   a1, a1, t3               # load-use
  jalr  x0, 0(ra)

# ---------------------------------------------------------------------------------
# handler: interrupts re-arm the timer (a different period each time) or disarm it;
# ecalls skip the ecall. Uses only x18-x27.
# ---------------------------------------------------------------------------------
handler:
  csrr  x25, mepc
  csrr  x26, mcause
  csrr  x27, mstatus
  bltz  x26, hirq                # bit 31 set: an interrupt
  addi  x23, x23, 1              # an exception: the kernel's ecall
  addi  x19, x25, 4
  csrw  mepc, x19
  mret
hirq:
  addi  x24, x24, 1
  li    x18, TIMER
  beqz  x22, hdisarm
  addi  x22, x22, -1
  slli  x20, x24, 3              # next period: 9 + (7 * count) mod 32 cycles
  sub   x20, x20, x24
  andi  x20, x20, 31
  addi  x20, x20, 9
  lw    x19, 0(x18)              # mtime
  add   x19, x19, x20
  sw    x19, 8(x18)              # the next alarm (this also clears the irq line)
  mret                           # no +4: the victim has not run yet
hdisarm:
  li    x19, -1
  sw    x19, 12(x18)             # mtimecmp high = all ones: never again
  mret
