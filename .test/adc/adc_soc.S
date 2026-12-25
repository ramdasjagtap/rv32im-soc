# adc_soc.S - self-checking test: the ADC block inside your soc (step 16a-2)
#
# Reports through EXIT: 0 = pass, n = test n failed. The testbench plays the XADC: channel n
# always gives the value 0x100 + 0x11 * n.
#   test 1: after reset STATUS = 0, IRQ_EN = 0, A0 = 0
#   test 2: NEW goes to 1; then A0, A5 and TEMP hold the values of channels 17, 29 and 0
#   test 3: IRQ_EN written through the soc reads back
#   test 4: three samples by interrupt: mcause 0x8000000B, CLAIM = 6 each time
#   test 5: the GPIO, the PWM and the RAM still answer (nothing was disturbed)

.equ EXIT, 0x10000004
.equ GPIO, 0x10003000
.equ INTC, 0x10006000
.equ PWM,  0x10007000
.equ ADC,  0x10008000

.macro EXPECT reg, val, n
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.globl _start
_start:
  la    t0, handler
  csrw  mtvec, t0
  li    s0, ADC
  lw    t0, 0x00(s0)
  EXPECT t0, 0, 1
  lw    t0, 0x04(s0)
  EXPECT t0, 0, 1
  lw    t0, 0x10(s0)
  EXPECT t0, 0, 1

  li    t1, 3000                 # wait until NEW = 1 and a whole round has passed
1:lw    t0, 0x00(s0)
  bnez  t0, 2f
  addi  t1, t1, -1
  bnez  t1, 1b
  li    a0, 2
  j     exit
2:li    t1, 500
3:addi  t1, t1, -1
  bnez  t1, 3b
  lw    t0, 0x10(s0)
  EXPECT t0, 0x221, 2
  lw    t0, 0x24(s0)
  EXPECT t0, 0x2ED, 2
  lw    t0, 0x28(s0)
  EXPECT t0, 0x100, 2

  li    t0, 1
  sw    t0, 0x00(s0)             # forget the old sample
  sw    t0, 0x04(s0)
  lw    t0, 0x04(s0)
  EXPECT t0, 1, 3

  li    s1, 0                    # s1: interrupts, s2: wrong ones
  li    s2, 0
  li    t0, INTC
  li    t1, 64
  sw    t1, 4(t0)                # only source 6
  li    t1, 0x800
  csrw  mie, t1
  csrsi mstatus, 8
  li    t1, 6000
4:addi  t1, t1, -1
  beqz  t1, 5f
  li    t2, 3
  blt   s1, t2, 4b
5:csrci mstatus, 8
  li    t2, 3
  blt   s1, t2, 6f
  beqz  s2, 7f
6:li    a0, 4
  j     exit

7:li    t1, GPIO
  li    t0, 0x700
  sw    t0, 8(t1)
  lw    t0, 8(t1)
  EXPECT t0, 0x700, 5
  li    t1, PWM
  lw    t0, 0(t1)
  EXPECT t0, 50000, 5
  li    t1, 0x10000
  li    t0, 0x12345678
  sw    t0, 0(t1)
  lw    t0, 0(t1)
  EXPECT t0, 0x12345678, 5
  li    a0, 0
exit:
  li    t0, EXIT
  sw    a0, 0(t0)
done:
  j     done

  .align 2
handler:                         # uses t3..t5 only
  csrr  t3, mcause
  li    t4, 0x8000000B
  bne   t3, t4, 8f
  li    t3, INTC
  lw    t4, 8(t3)
  li    t5, 6
  beq   t4, t5, 9f
8:addi  s2, s2, 1
9:addi  s1, s1, 1
  li    t4, 1
  sw    t4, 0x00(s0)             # clear NEW
  li    t5, 20                   # a storm of interrupts would never end: stop it
  blt   s1, t5, 10f
  sw    zero, 0x04(s0)
  addi  s2, s2, 1
10:mret
