# dma_soc.S - self-checking test: DMA inside your soc (step 6d-3)
#
# Reports through EXIT: 0 = pass, n = test n failed.
#   test 1: STATUS = 0 after reset; RAM, DEV and COUNT read back through the soc
#   test 2: DMA sends 40 bytes to the UART while the CPU stores to and loads from its RAM all the time
#   test 3: DMA reads 100 bytes from the SPI into an odd address while the CPU uses devices (GPIO, PWM),
#           its RAM and the program memory; every value must be right
#   test 4: all 100 bytes are right, and their neighbours did not change
#   test 5: exactly one interrupt, mcause 0x8000000B, CLAIM = 5
#   test 6: COUNT = 0 does nothing
#   test 7: DMA can write to every device: one byte (1) to a register of each

.equ EXIT, 0x10000004
.equ UART, 0x10001000
.equ GPIO, 0x10003000
.equ SPI,  0x10004000
.equ INTC, 0x10006000
.equ PWM,  0x10007000
.equ DMA,  0x10009000
.equ TEXT, 0x00010103
.equ BUF,  0x00010243
.equ WORK, 0x00010800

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
  li    s0, DMA
  li    s1, 0                    # s1: interrupts, s2: wrong ones
  li    s2, 0
# ---- test 1
  lw    t0, 0x10(s0)
  EXPECT t0, 0, 1
  li    t1, TEXT
  sw    t1, 0x00(s0)
  li    t1, UART
  sw    t1, 0x04(s0)
  li    t1, 40
  sw    t1, 0x08(s0)
  lw    t0, 0x00(s0)
  EXPECT t0, TEXT, 1
  lw    t0, 0x04(s0)
  EXPECT t0, UART, 1
  lw    t0, 0x08(s0)
  EXPECT t0, 40, 1
# ---- test 2: the text is '0', '1', '2', ... (40 bytes)
  li    t1, TEXT
  li    t2, 48
  li    t3, 88
1:sb    t2, 0(t1)
  addi  t1, t1, 1
  addi  t2, t2, 1
  bne   t2, t3, 1b
  li    t0, 0x11                 # START, ready wire 1 (UART)
  sw    t0, 0x0C(s0)
  li    s3, 0
  li    s4, WORK
2:addi  s3, s3, 1
  sw    s3, 0(s4)                # the CPU works in its RAM: 8 stores, then 8 loads
  sw    s3, 4(s4)
  sw    s3, 8(s4)
  sw    s3, 12(s4)
  sw    s3, 16(s4)
  sw    s3, 20(s4)
  sw    s3, 24(s4)
  sw    s3, 28(s4)
  lw    a1, 0(s4)
  lw    a2, 4(s4)
  lw    a3, 8(s4)
  lw    a4, 12(s4)
  lw    a5, 16(s4)
  lw    a6, 20(s4)
  lw    a7, 24(s4)
  lw    t5, 28(s4)
  bne   a1, s3, 3f
  bne   a2, s3, 3f
  bne   a3, s3, 3f
  bne   a4, s3, 3f
  bne   a5, s3, 3f
  bne   a6, s3, 3f
  bne   a7, s3, 3f
  bne   t5, s3, 3f
  li    t1, 4000
  beq   s3, t1, 3f               # it never ended
  andi  t1, s3, 7
  bnez  t1, 2b                   # look at STATUS only sometimes
  lw    t0, 0x10(s0)
  andi  t0, t0, 2
  beqz  t0, 2b
  j     4f
3:li    a0, 2
  j     exit
4:sw    t0, 0x10(s0)             # clear DONE
# ---- test 3
  li    t1, BUF-3
  li    t2, 0xEEEEEEEE
  li    t3, 28
5:sw    t2, 0(t1)
  addi  t1, t1, 4
  addi  t3, t3, -1
  bnez  t3, 5b
  li    t1, SPI
  li    t0, 0x200                # divider 2, mode 0
  sw    t0, 0x08(t1)
  sw    zero, 0x0C(t1)
  li    t0, INTC
  li    t1, 32                   # only source 5
  sw    t1, 4(t0)
  li    t1, 0x800
  csrw  mie, t1
  csrsi mstatus, 8
  li    t1, BUF
  sw    t1, 0x00(s0)
  li    t1, SPI
  sw    t1, 0x04(s0)
  li    t1, 100
  sw    t1, 0x08(s0)
  li    t0, 0x2F                 # START, DIR, KICK, IE, ready wire 2 (SPI)
  sw    t0, 0x0C(s0)
  li    s5, GPIO
  li    s7, PWM
  li    s6, 0x8000               # program memory, far above this program
  li    s3, 0
6:addi  s3, s3, 1
  sw    s3, 0(s5)                # six device stores in a row, then six device loads
  sw    s3, 8(s5)
  sw    s3, 0x10(s7)
  sw    s3, 0x14(s7)
  sw    s3, 0x18(s7)
  sw    s3, 0x1C(s7)
  lw    a1, 0(s5)
  lw    a2, 8(s5)
  lw    a3, 0x10(s7)
  lw    a4, 0x14(s7)
  lw    a6, 0x18(s7)
  lw    a7, 0x1C(s7)
  sw    s3, 0(s4)
  lw    a5, 0(s4)
  sw    s3, 0(s6)
  bne   a1, s3, 7f
  bne   a2, s3, 7f
  bne   a3, s3, 7f
  bne   a4, s3, 7f
  bne   a6, s3, 7f
  bne   a7, s3, 7f
  bne   a5, s3, 7f
  addi  s6, s6, 4
  li    t1, 4000
  beq   s3, t1, 7f
  beqz  s1, 6b                   # until the interrupt came
  j     8f
7:csrci mstatus, 8
  li    a0, 3
  j     exit
8:li    t1, 300                  # a second interrupt would come now
9:addi  t1, t1, -1
  bnez  t1, 9b
  csrci mstatus, 8
# ---- test 4: byte n of the SPI is 0x30 + 0x1D * n
  li    t1, BUF
  lbu   t0, -1(t1)
  EXPECT t0, 0xEE, 4
  lbu   t0, 100(t1)
  EXPECT t0, 0xEE, 4
  li    t2, 0x30
  li    t3, 100
10:lbu  t0, 0(t1)
  andi  t2, t2, 0xFF
  beq   t0, t2, 11f
  li    a0, 4
  j     exit
11:addi t1, t1, 1
  addi  t2, t2, 0x1D
  addi  t3, t3, -1
  bnez  t3, 10b
# ---- test 5
  EXPECT s1, 1, 5
  EXPECT s2, 0, 5
# ---- test 6
  sw    zero, 0x08(s0)
  li    t0, 0x11
  sw    t0, 0x0C(s0)
  li    t1, 50
12:addi t1, t1, -1
  bnez  t1, 12b
  lw    t0, 0x10(s0)
  EXPECT t0, 0, 6
# ---- test 7
  li    t1, WORK
  li    t0, 1
  sb    t0, 0(t1)
  li    s7, WORK+16
  li    t0, GPIO+0x00            # OUT
  sw    t0, 0(s7)
  li    t0, 0x10005000+0x0C      # I2C IRQ
  sw    t0, 4(s7)
  li    t0, SPI+0x08             # CTRL
  sw    t0, 8(s7)
  li    t0, 0x10002000+0x08      # TIMER mtimecmp low
  sw    t0, 12(s7)
  li    t0, INTC+0x04            # ENABLE
  sw    t0, 16(s7)
  li    t0, PWM+0x10             # DUTY0
  sw    t0, 20(s7)
  li    t0, 0x10008000+0x04      # ADC IRQ_EN
  sw    t0, 24(s7)
  sw    zero, 28(s7)
  li    a0, 0x71                 # 0x71, 0x72, ...: which device failed
13:lw   s5, 0(s7)
  beqz  s5, 15f
  sw    t1, 0x00(s0)
  sw    s5, 0x04(s0)
  li    t0, 1
  sw    t0, 0x08(s0)
  sw    t0, 0x0C(s0)             # START, ready wire 0 (always 1)
  li    t2, 30
14:addi t2, t2, -1
  bnez  t2, 14b
  lw    t0, 0(s5)
  li    t2, 1
  bne   t0, t2, exit
  addi  a0, a0, 1
  addi  s7, s7, 4
  j     13b
15:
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
  bne   t3, t4, 20f
  li    t3, INTC
  lw    t4, 8(t3)
  li    t5, 5
  beq   t4, t5, 21f
20:addi s2, s2, 1
21:addi s1, s1, 1
  li    t4, 2
  sw    t4, 0x10(s0)             # clear DONE
  li    t5, 20                   # a storm of interrupts would never end: stop it
  blt   s1, t5, 22f
  csrw  mie, zero
22:mret
