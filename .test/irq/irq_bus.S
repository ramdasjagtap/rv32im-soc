# irq_bus.S - self-checking test: SPI and I2C done interrupts on irq_ext in your soc (step 13a-3)
#
# MISO is wired to MOSI, and an MPU6050 model is on the I2C bus. The testbench acts on a
# command letter written to CONSOLE (0x1000_0000):
#   'S' send one byte ('x') on uart_rx     'P' press GPIO pin 0     'R' release it
# Reports through EXIT: 0 = pass, n = test n failed.
#
#   test 1: SPI: with MIE = 0 the end of a byte raises mip.MEIP; clearing SPI DONE drops it
#   test 2: I2C: the same with the end of START
#   test 3: MIE on: one SPI byte is ONE interrupt, mcause 0x8000000B, the byte is right
#   test 4: a START, WRITE 0xD0, STOP conversation: three I2C interrupts, the MPU6050 answers
#   test 5: an SPI byte during an I2C command: both are served, once each
#   test 6: the UART and the GPIO still reach the shared line
#   test 7: IE = 0: silent; and the handler never ran for nothing
#
# main uses t0-t6, a0-a7, s0, s1; the handler uses only x18-x27 (s2-s11).

.equ CONSOLE, 0x10000000
.equ EXIT,    0x10000004
.equ UART,    0x10001000
.equ GPIO,    0x10003000
.equ SPI,     0x10004000
.equ I2C,     0x10005000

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

.globl _start
_start:
  li    x21, 0                   # SPI interrupts
  li    x22, 0                   # I2C interrupts
  li    x23, 0                   # UART bytes
  li    x24, 0                   # the last SPI byte
  li    x25, 0                   # GPIO interrupts
  li    x27, 0                   # handler entries with nothing to do
  la    t0, handler
  csrw  mtvec, t0
  li    a5, CONSOLE
  li    s0, SPI
  li    s1, I2C
  li    t0, 0x10006000           # the interrupt controller (step 13b); a free page before that
  li    t1, 0x1E
  sw    t1, 4(t0)                # ENABLE: UART, GPIO, SPI, I2C
  li    t1, 0x800
  csrs  mie, t1                  # MEIE on; MIE (mstatus) still off

  # ---- 1. SPI on the line ----
  li    t0, 0x0204               # div 2, IE, mode 0
  sw    t0, 8(s0)
  MEIP  t0
  EXPECT t0, 0, 1                # idle: nothing
  li    t0, 0x5A
  sw    t0, 0(s0)
  WAITMEIP 1
  li    t0, 2
  sw    t0, 4(s0)                # clear DONE
  nop
  nop
  MEIP  t0
  EXPECT t0, 0, 1

  # ---- 2. I2C on the line ----
  li    t0, 1
  sw    t0, 12(s1)               # IE
  MEIP  t0
  EXPECT t0, 0, 2
  sw    x0, 8(s1)                # START
  WAITMEIP 2
  li    t0, 3
  sw    t0, 12(s1)               # clear DONE, keep IE
  nop
  nop
  MEIP  t0
  EXPECT t0, 0, 2
  EXPECT x21, 0, 2               # MIE = 0: nothing was taken so far
  EXPECT x22, 0, 2
  EXPECT x27, 0, 2

  # ---- 3. one SPI byte, one interrupt ----
  csrsi mstatus, 8
  li    t0, 0xC3
  sw    t0, 0(s0)
  WAITFOR x21, 1, 3
  EXPECT x26, 0x8000000B, 3
  EXPECT x24, 0xC3, 3
  WAIT  300
  EXPECT x21, 1, 3
  EXPECT x22, 0, 3

  # ---- 4. an I2C conversation (START was sent in test 2) ----
  li    t0, 0xD0
  sw    t0, 0(s1)
  li    t0, 2
  sw    t0, 8(s1)                # WRITE the address
  WAITFOR x22, 1, 4
  lw    t0, 4(s1)
  EXPECT t0, 0, 4                # BUSY = 0, NACK = 0: the MPU6050 answered
  li    t0, 1
  sw    t0, 8(s1)                # STOP
  WAITFOR x22, 2, 4
  sw    x0, 8(s1)                # START
  WAITFOR x22, 3, 4
  WAIT  300
  EXPECT x22, 3, 4
  EXPECT x21, 1, 4

  # ---- 5. an SPI byte while an I2C command runs ----
  li    t0, 1
  sw    t0, 8(s1)                # STOP
  li    t0, 0x3C
  sw    t0, 0(s0)
  WAITFOR x21, 2, 5
  WAITFOR x22, 4, 5
  EXPECT x24, 0x3C, 5
  WAIT  300
  EXPECT x21, 2, 5
  EXPECT x22, 4, 5

  # ---- 6. the old devices ----
  li    t0, 1
  li    t2, GPIO
  sw    t0, 12(t2)               # IRQ_EN pin 0
  CMD   'S'
  WAITFOR x23, 1, 6
  CMD   'P'
  WAITFOR x25, 1, 6
  CMD   'R'

  # ---- 7. IE = 0 ----
  li    t0, 0x0200
  sw    t0, 8(s0)
  sw    x0, 12(s1)
  li    t0, 0x77
  sw    t0, 0(s0)
  sw    x0, 8(s1)                # START
  WAIT  1500
  EXPECT x21, 2, 7
  EXPECT x22, 4, 7
  lw    t0, 4(s0)
  EXPECT t0, 2, 7                # but both are remembered
  lw    t0, 12(s1)
  EXPECT t0, 2, 7
  EXPECT x27, 0, 7

  csrci mstatus, 8
  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done

# ---- the handler: ask each device; "called" means DONE and IE ----
handler:
  csrr  x26, mcause
  li    x20, 0                   # did any device answer?
  li    x18, SPI
  lw    x19, 4(x18)              # STATUS bit 1 = DONE
  andi  x19, x19, 2
  beqz  x19, hi2c
  sw    x19, 4(x18)              # clear it
  lw    x24, 0(x18)              # the byte
  addi  x21, x21, 1
  li    x20, 1
hi2c:
  li    x18, I2C
  lw    x19, 12(x18)             # IRQ bit 1 = DONE
  andi  x19, x19, 2
  beqz  x19, huart
  li    x19, 3
  sw    x19, 12(x18)             # clear DONE, keep IE
  addi  x22, x22, 1
  li    x20, 1
huart:
  li    x18, UART
  lw    x19, 4(x18)
  andi  x19, x19, 2
  beqz  x19, hgpio
  lw    x19, 8(x18)
  li    x19, 2
  sw    x19, 4(x18)
  addi  x23, x23, 1
  li    x20, 1
hgpio:
  li    x18, GPIO
  lw    x19, 16(x18)
  beqz  x19, hend
  sw    x19, 16(x18)
  addi  x25, x25, 1
  li    x20, 1
hend:
  bnez  x20, 1f
  addi  x27, x27, 1
1:
  mret
