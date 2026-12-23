# irq_intc.S - self-checking test: the interrupt controller inside your soc (step 13b-2)
#
# MISO is wired to MOSI, and an MPU6050 model is on the I2C bus. The testbench acts on a
# command letter written to CONSOLE (0x1000_0000):
#   'S' send one byte ('x') on uart_rx     'P' press GPIO pin 0     'R' release it
# Reports through EXIT: 0 = pass, n = test n failed.
#
#   test 1: ENABLE reads 6 after reset, CLAIM and PENDING read 0
#   test 2: an SPI byte ends while SPI is not enabled: PENDING = 8, CLAIM = 0, no MEIP
#   test 3: enable it: MEIP rises, CLAIM = 3; clear DONE in the SPI: CLAIM = 0, MEIP drops
#   test 4: the end of an I2C START: CLAIM = 4
#   test 5: all four devices ask (MIE = 0): served one by one, CLAIM says 1, 2, 3, 4, 0
#   test 6: the same by interrupt, with the short handler (while CLAIM != 0): order 1, 2, 3, 4,
#           each once, all inside ONE trap
#
# main uses t0-t6, a0-a7, s0, s1; the handler uses only x18-x27 (s2-s11).

.equ CONSOLE, 0x10000000
.equ EXIT,    0x10000004
.equ UART,    0x10001000
.equ GPIO,    0x10003000
.equ SPI,     0x10004000
.equ I2C,     0x10005000
.equ INTC,    0x10006000

.macro EXPECT reg, val, n
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm
.macro CMD c
  li    t0, \c
  sw    t0, 0(a5)
.endm
.macro WAIT n
  li    t5, \n
98:
  addi  t5, t5, -1
  bnez  t5, 98b
.endm
.macro WAITFOR reg, val, test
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
.macro MEIP reg
  csrr  \reg, mip
  li    t1, 0x800
  and   \reg, \reg, t1
.endm
.macro WAITMEIP test            # wait until the line is up, or fail
  li    t5, 20000
98:
  MEIP  t0
  bnez  t0, 99f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \test
  j     exit
99:
.endm

.macro CLAIM val, test
  lw    t0, 8(a4)
  EXPECT t0, \val, \test
.endm
.macro ALLFOUR test             # make all four devices ask, MIE = 0
  li    t0, 0x5A
  sw    t0, 0(s0)                # an SPI byte
  li    t0, 1
  sw    t0, 8(s1)                # an I2C STOP
  CMD   'P'
  CMD   'S'
  li    t5, 20000
98:
  lw    t0, 0(a4)                # PENDING
  li    t6, 0x1E
  beq   t0, t6, 99f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \test
  j     exit
99:
.endm

.globl _start
_start:
  li    x24, 0                   # the order of service, one hex digit each
  li    x25, 0                   # traps taken
  la    t0, handler
  csrw  mtvec, t0
  li    a4, INTC
  li    a5, CONSOLE
  li    s0, SPI
  li    s1, I2C
  li    t1, 0x800
  csrs  mie, t1                  # MEIE on; MIE (mstatus) still off
  li    t0, 0x0204               # SPI: div 2, IE, mode 0
  sw    t0, 8(s0)
  li    t0, 1
  sw    t0, 12(s1)               # I2C: IE
  li    t2, GPIO
  sw    t0, 12(t2)               # GPIO: IRQ_EN pin 0

  # ---- 1. after reset ----
  lw    t0, 4(a4)
  EXPECT t0, 6, 1
  lw    t0, 0(a4)
  EXPECT t0, 0, 1
  CLAIM 0, 1

  # ---- 2. raised, not enabled ----
  li    t0, 0x33
  sw    t0, 0(s0)
  WAIT  100
  lw    t0, 0(a4)
  EXPECT t0, 8, 2
  CLAIM 0, 2
  MEIP  t0
  EXPECT t0, 0, 2

  # ---- 3. enable it ----
  li    t0, 0x1E
  sw    t0, 4(a4)
  nop
  nop
  MEIP  t0
  EXPECT t0, 0x800, 3
  CLAIM 3, 3
  li    t0, 2
  sw    t0, 4(s0)                # clear DONE
  nop
  nop
  CLAIM 0, 3
  MEIP  t0
  EXPECT t0, 0, 3

  # ---- 4. the I2C ----
  sw    x0, 8(s1)                # START
  WAITMEIP 4
  CLAIM 4, 4
  li    t0, 3
  sw    t0, 12(s1)
  nop
  nop
  CLAIM 0, 4

  # ---- 5. all four, by hand ----
  ALLFOUR 5
  CLAIM 1, 5
  li    t2, UART
  li    t0, 2
  sw    t0, 4(t2)
  nop
  nop
  CLAIM 2, 5
  li    t2, GPIO
  li    t0, 1
  sw    t0, 16(t2)
  nop
  nop
  CLAIM 3, 5
  li    t0, 2
  sw    t0, 4(s0)
  nop
  nop
  CLAIM 4, 5
  li    t0, 3
  sw    t0, 12(s1)
  nop
  nop
  CLAIM 0, 5
  CMD   'R'
  WAIT  300

  # ---- 6. all four, by interrupt ----
  sw    x0, 8(s1)                # START first: a STOP needs an open conversation
  WAITMEIP 6
  li    t0, 3
  sw    t0, 12(s1)
  ALLFOUR 6
  csrsi mstatus, 8               # now let them in
  WAIT  300
  csrci mstatus, 8
  EXPECT x24, 0x1234, 6
  EXPECT x25, 1, 6
  EXPECT x26, 0x8000000B, 6

  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done

# ---- the short handler: ask once, serve, ask again ----
handler:
  csrr  x26, mcause
  addi  x25, x25, 1
  li    x18, INTC
hnext:
  lw    x19, 8(x18)              # CLAIM
  beqz  x19, hend
  slli  x24, x24, 4
  add   x24, x24, x19            # write down who
  li    x20, 1
  beq   x19, x20, huart
  li    x20, 2
  beq   x19, x20, hgpio
  li    x20, 3
  beq   x19, x20, hspi
  li    x20, 4
  beq   x19, x20, hi2c
  sw    x0, 4(x18)               # unknown: switch everything off
  j     hend
huart:
  li    x21, UART
  li    x20, 2
  sw    x20, 4(x21)
  j     hnext
hgpio:
  li    x21, GPIO
  li    x20, 1
  sw    x20, 16(x21)
  j     hnext
hspi:
  li    x21, SPI
  li    x20, 2
  sw    x20, 4(x21)
  j     hnext
hi2c:
  li    x21, I2C
  li    x20, 3
  sw    x20, 12(x21)
  j     hnext
hend:
  mret
