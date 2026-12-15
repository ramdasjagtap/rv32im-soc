# irq_gpio.S - self-checking test: the GPIO and the UART share irq_ext in your soc (step 10b-2)
#
# The testbench is the outside world. Each time this program writes a command letter to
# CONSOLE (0x1000_0000) it acts on it:
#   'P' press GPIO pin 0 (and hold it)     'Q' press GPIO pin 2 (and hold it)
#   'R' release all pins                   'S' send one byte ('x') on uart_rx
#   'B' press pin 0 AND send a byte, at the same moment
# Reports through EXIT: 0 = pass, n = test n failed.
#
#   test 1: a press on a pin with IRQ_EN = 0 does not raise mip.MEIP
#   test 2: with IRQ_EN = 1 a press raises mip.MEIP (the shared line), but MIE = 0: not taken;
#           clearing IRQ_PEND (write 1) drops MEIP again
#   test 3: MIE on: a press is taken by an interrupt, mcause 0x8000000B, and it is ONE
#           interrupt for one press although the pin stays held (edge, W1C in the handler)
#   test 4: release and press again: a second interrupt
#   test 5: a UART byte on the same line: the handler finds the UART, the GPIO count stays
#   test 6: a press and a byte at the same moment: both are served, none is lost
#   test 7: pin 2: the handler sees IRQ_PEND bit 2
#
# The handler finds the device by asking each one (polling the sources):
#   UART_STATUS bit 1 (rx_valid)?  -> read the byte, clear rx_valid, count in x23
#   GPIO IRQ_PEND != 0?            -> write the same bits back (W1C), count in x25,
#                                     OR the bits into x24
# main uses t0-t6, a0-a7, s0, s1; the handler uses only x18-x27 (s2-s11).

.equ CONSOLE, 0x10000000
.equ EXIT,    0x10000004
.equ UART,    0x10001000
.equ GPIO,    0x10003000

.macro EXPECT reg, val, n
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.macro CMD c                    # ask the testbench to act
  li    t0, \c
  sw    t0, 0(a5)
.endm

.macro WAIT n                   # let n loop passes go by (about 3n cycles)
  li    t5, \n
98:
  addi  t5, t5, -1
  bnez  t5, 98b
.endm

.macro WAITFOR reg, val, test   # wait until reg == val, or fail
  li    t5, 20000
98:
  li    t6, \val
  beq   \reg, t6, 99f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \test
  j     exit
99:
.endm

.globl _start
_start:
  li    x23, 0                   # UART bytes taken
  li    x24, 0                   # IRQ_PEND bits seen (OR)
  li    x25, 0                   # GPIO interrupts taken
  li    x27, 0                   # handler entries with nothing to do
  la    t0, handler
  csrw  mtvec, t0
  li    a4, UART
  li    a5, CONSOLE
  li    s0, GPIO
  li    t1, 0x800
  csrs  mie, t1                  # MEIE on; MIE (mstatus) still off

  # ---- 1. IRQ_EN = 0: a press does not reach the line ----
  CMD   'P'
  WAIT  40
  csrr  t0, mip
  li    t1, 0x800
  and   t0, t0, t1
  EXPECT t0, 0, 1
  lw    t0, 16(s0)
  EXPECT t0, 0, 1                # and nothing recorded
  CMD   'R'
  WAIT  40

  # ---- 2. IRQ_EN = 1: MEIP rises, MIE = 0 so it is not taken; W1C drops it ----
  li    t0, 0x5
  sw    t0, 12(s0)               # IRQ_EN: pins 0 and 2
  CMD   'P'
  li    t5, 20000
2:
  csrr  t0, mip
  li    t1, 0x800
  and   t0, t0, t1
  bnez  t0, 3f
  addi  t5, t5, -1
  bnez  t5, 2b
  li    a0, 2                    # never rose: is the GPIO's irq ORed into irq_ext?
  j     exit
3:
  EXPECT x25, 0, 2               # pending but not taken
  lw    t0, 16(s0)
  EXPECT t0, 1, 2                # IRQ_PEND bit 0
  li    t0, 1
  sw    t0, 16(s0)               # W1C
  nop
  nop
  csrr  t0, mip
  li    t1, 0x800
  and   t0, t0, t1
  EXPECT t0, 0, 2                # the line dropped
  CMD   'R'
  WAIT  40

  # ---- 3. MIE on: one press, one interrupt, although the pin stays held ----
  csrsi mstatus, 8
  CMD   'P'
  WAITFOR x25, 1, 3
  EXPECT x26, 0x8000000B, 3      # mcause: machine external
  WAIT  300                      # pin still held: no second interrupt
  EXPECT x25, 1, 3
  EXPECT x27, 0, 3

  # ---- 4. release, press again ----
  CMD   'R'
  WAIT  40
  EXPECT x25, 1, 4               # releasing is not an edge
  CMD   'P'
  WAITFOR x25, 2, 4
  CMD   'R'
  WAIT  40

  # ---- 5. a UART byte on the same line ----
  CMD   'S'
  WAITFOR x23, 1, 5
  EXPECT x25, 2, 5               # not mistaken for a press
  EXPECT x26, 0x8000000B, 5

  # ---- 6. a press and a byte at the same moment ----
  li    x24, 0
  CMD   'B'
  WAITFOR x23, 2, 6
  WAITFOR x25, 3, 6
  WAIT  300
  EXPECT x23, 2, 6
  EXPECT x25, 3, 6
  EXPECT x24, 1, 6
  CMD   'R'
  WAIT  40

  # ---- 7. pin 2 ----
  li    x24, 0
  CMD   'Q'
  WAITFOR x25, 4, 7
  EXPECT x24, 4, 7               # IRQ_PEND bit 2
  CMD   'R'
  WAIT  40
  EXPECT x27, 0, 7               # the handler never ran for nothing

  csrci mstatus, 8
  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done

# ---- the handler: ask each device whether it interrupted ----
handler:
  csrr  x26, mcause
  li    x22, 0                   # did any device answer?
  li    x18, UART
  lw    x19, 4(x18)              # UART_STATUS
  andi  x19, x19, 2              # rx_valid?
  beqz  x19, hgpio
  lw    x19, 8(x18)              # RXDATA
  li    x20, 2
  sw    x20, 4(x18)              # clear rx_valid
  addi  x23, x23, 1
  li    x22, 1
hgpio:
  li    x18, GPIO
  lw    x19, 16(x18)             # IRQ_PEND
  beqz  x19, hend
  sw    x19, 16(x18)             # W1C exactly the bits seen
  or    x24, x24, x19
  addi  x25, x25, 1
  li    x22, 1
hend:
  bnez  x22, 1f
  addi  x27, x27, 1              # entered, but no device was pending
1:
  mret
