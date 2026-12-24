# pwm_soc.S - self-checking test: the PWM block inside your soc (step 14a-2)
#
# Reports through EXIT: 0 = pass, n = test n failed.
#   test 1: after reset PERIOD = 50000, ENABLE = 0, DUTY0 = 0
#   test 2: PERIOD and the four duties written through the soc read back
#   test 3: the GPIO and the RAM still answer (nothing was disturbed)
# Then it switches the four channels on, and the testbench measures the pins.

.equ EXIT, 0x10000004
.equ GPIO, 0x10003000
.equ PWM,  0x10007000

.macro EXPECT reg, val, n
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.globl _start
_start:
  li    s0, PWM
  lw    t0, 0x00(s0)
  EXPECT t0, 50000, 1
  lw    t0, 0x04(s0)
  EXPECT t0, 0, 1
  lw    t0, 0x10(s0)
  EXPECT t0, 0, 1

  li    t0, 1000
  sw    t0, 0x00(s0)
  li    t0, 250
  sw    t0, 0x10(s0)
  li    t0, 500
  sw    t0, 0x14(s0)
  li    t0, 750
  sw    t0, 0x18(s0)
  li    t0, 20
  sw    t0, 0x1C(s0)
  lw    t0, 0x00(s0)
  EXPECT t0, 1000, 2
  lw    t0, 0x10(s0)
  EXPECT t0, 250, 2
  lw    t0, 0x14(s0)
  EXPECT t0, 500, 2
  lw    t0, 0x18(s0)
  EXPECT t0, 750, 2
  lw    t0, 0x1C(s0)
  EXPECT t0, 20, 2

  li    t1, GPIO
  li    t0, 0x700
  sw    t0, 8(t1)
  lw    t0, 8(t1)
  EXPECT t0, 0x700, 3
  li    t1, 0x10000
  li    t0, 0x12345678
  sw    t0, 0(t1)
  lw    t0, 0(t1)
  EXPECT t0, 0x12345678, 3

  li    t0, 15
  sw    t0, 0x04(s0)             # all four on
  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done
