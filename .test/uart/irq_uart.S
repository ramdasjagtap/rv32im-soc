# irq_uart.S - self-checking test of the UART receive interrupt in your soc (step 9e)
#
# The testbench plays the PC: each time this program writes 'S' to CONSOLE (0x1000_0000),
# the PC sends the next letter of "abcdefghijklmno" on uart_rx (CLKS_PER_BIT = 16).
# The handler echoes every letter it receives through the interrupt in upper case;
# the testbench checks the echo. Reports through EXIT: 0 = pass, n = test n failed.
#
#   test 1: mie.MEIE (bit 11) is writable
#   test 2: mip.MEIP (bit 11) shows rx_valid; no interrupt while MIE = 0
#   test 3: with MEIE and MIE on, each byte is taken by an interrupt: mcause 0x8000000B
#   test 4: priority: UART and timer pending together -> the UART (external) goes first
#   test 5: timer interrupts and UART interrupts mixed while main works: main's result is
#           unchanged, every alarm and every byte is handled exactly once
#
# main uses t0-t6, a0-a7, s0, s1; the handler uses only x18-x27 (s2-s11):
# Handler registers: x22 alarms to arm, x23 bytes, x24 timer interrupts,
# x26 last mcause, x21 = pointer into the mcause log at LOG.

.equ CONSOLE, 0x10000000
.equ EXIT,    0x10000004
.equ UART,    0x10001000
.equ TIMER,   0x10002000
.equ LOG,     0x00010200
.equ ALARMS,  40

.macro EXPECT reg, val, n
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.macro SEND                     # ask the PC for the next letter
  li    t0, 'S'
  sw    t0, 0(a5)
.endm

.macro WAITBYTES n, test        # wait until the handler has taken n bytes in total
  li    t5, 20000
98:
  li    t6, \n
  beq   x23, t6, 99f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \test
  j     exit
99:
.endm

.globl _start
_start:
  li    x22, 0
  li    x23, 0
  li    x24, 0
  li    x21, LOG
  la    t0, handler
  csrw  mtvec, t0
  li    s0, TIMER
  li    a4, UART
  li    a5, CONSOLE

  # ---- 1. mie.MEIE ----
  li    t1, 0x800
  csrs  mie, t1
  csrr  t0, mie
  and   t0, t0, t1
  EXPECT t0, 0x800, 1
  csrc  mie, t1
  csrr  t0, mie
  EXPECT t0, 0, 1

  # ---- 2. mip.MEIP follows rx_valid; MIE = 0: no interrupt ----
  csrr  t0, mip
  li    t1, 0x800
  and   t0, t0, t1
  EXPECT t0, 0, 2
  csrs  mie, t1                  # MEIE on, but MIE (mstatus) still off
  SEND                           # PC sends 'a'
  li    t5, 20000
2:
  csrr  t0, mip
  and   t0, t0, t1
  bnez  t0, 3f                   # MEIP = 1: a byte is waiting
  addi  t5, t5, -1
  bnez  t5, 2b
  li    a0, 2
  j     exit
3:
  EXPECT x23, 0, 2               # pending, but not taken
  lw    t0, 8(a4)                # RXDATA
  andi  t0, t0, 0xff
  EXPECT t0, 'a', 2
  li    t0, 2
  sw    t0, 4(a4)                # clear rx_valid
  nop
  nop
  csrr  t0, mip
  li    t1, 0x800
  and   t0, t0, t1
  EXPECT t0, 0, 2                # the line dropped

  # ---- 3. interrupts on: 4 bytes, each through the handler ----
  csrsi mstatus, 8
  SEND
  WAITBYTES 1, 3
  li    t0, 0x8000000B
  EXPECT x26, 0x8000000B, 3      # mcause: interrupt + 11 (machine external)
  SEND
  WAITBYTES 2, 3
  SEND
  WAITBYTES 3, 3
  SEND
  WAITBYTES 4, 3

  # ---- 4. both pending at once: the UART goes first ----
  csrci mstatus, 8
  li    x21, LOG
  li    x22, 0                   # the timer handler disarms after this one
  sw    x0, 12(s0)
  sw    x0, 8(s0)                # timer: an alarm in the past -> MTIP = 1
  li    t1, 0x80
  csrs  mie, t1                  # MTIE on too
  SEND                           # PC sends a byte -> MEIP = 1
  li    t1, 0x880
  li    t5, 20000
4:
  csrr  t0, mip
  and   t0, t0, t1
  beq   t0, t1, 5f               # both pending
  addi  t5, t5, -1
  bnez  t5, 4b
  li    a0, 4
  j     exit
5:
  csrsi mstatus, 8               # now both are taken, one after the other
  WAITBYTES 5, 4
  nop
  nop
  li    t0, LOG
  lw    t1, 0(t0)
  EXPECT t1, 0x8000000B, 4       # first the UART
  lw    t1, 4(t0)
  EXPECT t1, 0x80000007, 4       # then the timer

  # ---- 5. both kinds of interrupts while main works ----
  csrci mstatus, 8
  jal   s1, work                 # reference result, no interrupts
  mv    a3, a1
  li    x24, 0
  li    x22, ALARMS
  lw    t0, 0(s0)
  addi  t0, t0, 30
  sw    t0, 8(s0)
  sw    x0, 12(s0)               # periodic timer from now on
  csrsi mstatus, 8
  li    a6, 5                    # bytes taken so far
  li    a7, 14                   # 14 letters through the interrupt in total (b..o)
6:
  SEND                           # ask for the next letter...
  jal   s1, work                 # ...and work while it arrives
  bne   a1, a3, fail5
  addi  a6, a6, 1
  li    t5, 20000
7:
  beq   x23, a6, 8f
  addi  t5, t5, -1
  bnez  t5, 7b
  li    a0, 5
  j     exit
8:
  blt   a6, a7, 6b
  li    t5, 20000               # let the remaining alarms fire
9:
  addi  t5, t5, -1
  beqz  t5, 10f
  bnez  x22, 9b
  nop
  nop
  nop
  nop
10:
  csrci mstatus, 8
  EXPECT x24, ALARMS+1, 5
  EXPECT x23, 14, 5

  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done
fail5:
  li    a0, 5
  j     exit

# ---- work: a loop with load-use pairs, mul and div; result in a1 (uses t0-t4, a1) ----
work:
  li    a1, 0
  li    t0, 1
  li    t4, 0x10100
w1:
  sw    t0, 0(t4)
  lw    t1, 0(t4)
  addi  t1, t1, 5                # load-use
  mul   t2, t1, t0
  add   a1, a1, t2
  li    t3, 3
  div   t2, t2, t3
  xor   a1, a1, t2
  addi  t0, t0, 1
  li    t3, 40
  blt   t0, t3, w1
  jalr  x0, 0(s1)

# ---- the handler: UART bytes are echoed in upper case, the timer re-arms or disarms ----
handler:
  csrr  x26, mcause
  sw    x26, 0(x21)              # log the cause
  addi  x21, x21, 4
  li    x18, 0x8000000B
  bne   x26, x18, htimer
  li    x18, UART
  lw    x19, 8(x18)              # RXDATA
  andi  x19, x19, 0xff
  li    x20, 2
  sw    x20, 4(x18)              # clear rx_valid: the interrupt line drops
  addi  x19, x19, -32            # upper case (the PC only sends a..z)
1:
  lw    x20, 4(x18)              # wait while the transmitter is busy
  andi  x20, x20, 1
  bnez  x20, 1b
  sw    x19, 0(x18)              # TXDATA: the echo
  addi  x23, x23, 1
  mret
htimer:
  addi  x24, x24, 1
  li    x18, TIMER
  beqz  x22, hdis
  addi  x22, x22, -1
  lw    x19, 0(x18)
  addi  x19, x19, 47             # every 47 cycles + the handler
  sw    x19, 8(x18)
  mret
hdis:
  li    x19, -1
  sw    x19, 12(x18)
  mret
