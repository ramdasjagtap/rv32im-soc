# i2c_soc.S - the I2C master inside the soc (step 12c-1): loads and stores at 0x1000_5000
#
# The testbench puts the MPU6050 model (address 0x68) on the pins. Checks itself and reports
# through EXIT (0x1000_0004): 0 = every test passed, n = test n failed.
# Run it with .test/run_soc_i2c.sh (make test-soc-i2c).

.macro EXPECT reg, val, n      # if (reg != val) exit(n)
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.macro COMMAND c, n            # CMD = c, wait while BUSY, t0 = STATUS (0 ACK, 2 NACK)
  li    t1, \c
  sw    t1, 8(s0)
  li    t5, 5000
98:
  lw    t0, 4(s0)
  andi  t2, t0, 1
  beqz  t2, 97f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \n                 # BUSY never went back to 0
  j     exit
97:
.endm

.macro SEND byte, n            # DATA = byte, CMD = WRITE
  li    t1, \byte
  sw    t1, 0(s0)
  COMMAND 2, \n
.endm

.globl _start
_start:
  li    s0, 0x10005000           # the I2C page
  li    s1, 0x10000004           # EXIT (testbench, io page)
  li    s2, 0x00010000           # RAM

  # 1. after reset STATUS = 0 (and not the testbench's io_rdata, 0xDEADBEEF)
  lw    t0, 4(s0)
  EXPECT t0, 0, 1

  # 2. a store to CMD starts a command: BUSY = 1 in the very next load
  li    t1, 0                    # START
  sw    t1, 8(s0)
  lw    t0, 4(s0)
  EXPECT t0, 1, 2
1:
  lw    t0, 4(s0)
  bnez  t0, 1b

  # 3. read WHO_AM_I
  SEND  0xD0, 3
  EXPECT t0, 0, 3
  SEND  0x75, 3
  EXPECT t0, 0, 3
  COMMAND 0, 3
  SEND  0xD1, 3
  EXPECT t0, 0, 3
  COMMAND 3, 3                   # READ, ack = 0
  lw    a1, 0(s0)
  EXPECT a1, 0x68, 3
  COMMAND 1, 3

  # 4. nobody at address 0x50: NACK
  COMMAND 0, 4
  SEND  0xA0, 4
  EXPECT t0, 2, 4
  COMMAND 1, 4

  # 5. RAM and the I2C side by side
  li    t1, 0x5A5A
  sw    t1, 0(s2)
  lw    t0, 0(s2)
  EXPECT t0, 0x5A5A, 5
  lw    t0, 4(s0)
  EXPECT t0, 2, 5

  li    a0, 0
exit:
  sw    a0, 0(s1)
done:
  j     done
