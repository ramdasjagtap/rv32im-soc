# gpio_soc.S - the GPIO inside the soc (step 10a-3): loads and stores at 0x1000_3000
#
# The testbench loops the pins back: gpio_in = {16'hCAFE, gpio_out[15:0]}.
# Checks itself and reports through the EXIT register (0x1000_0004):
#   0 = every test passed, n = test n failed.
# Run it with .test/run_soc_gpio.sh (make test-soc-gpio).

.macro EXPECT reg, val, n      # if (reg != val) exit(n)
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.globl _start
_start:
  li    s0, 0x10003000           # the GPIO page
  li    s1, 0x10000004           # EXIT (testbench, io page)
  li    s2, 0x00010000           # RAM
  li    s3, 0x1000000C           # LEDS (io page)

  # 1. after reset OUT and DIR read 0 (not the testbench's io_rdata, 0xDEADBEEF)
  lw    t0, 0(s0)
  EXPECT t0, 0, 1
  lw    t0, 8(s0)
  EXPECT t0, 0, 1

  # 2. OUT and DIR are writable through the soc
  li    t1, 0x2700
  sw    t1, 0(s0)
  li    t1, 0x3F00
  sw    t1, 8(s0)
  lw    t0, 0(s0)
  EXPECT t0, 0x2700, 2
  lw    t0, 8(s0)
  EXPECT t0, 0x3F00, 2

  # 3. IN reads the pins: {0xCAFE, OUT[15:0]}, a few cycles after OUT changed
  nop
  nop
  nop
  nop
  lw    t0, 4(s0)
  EXPECT t0, 0xCAFE2700, 3

  # 4. IN is read only: a store to it changes neither OUT nor DIR
  li    t1, -1
  sw    t1, 4(s0)
  lw    t0, 0(s0)
  EXPECT t0, 0x2700, 4
  lw    t0, 8(s0)
  EXPECT t0, 0x3F00, 4

  # 5. the io page still works: this store must come out on io_we (testbench checks)
  li    t1, 1
  sw    t1, 0(s3)

  # 6. RAM and the GPIO side by side
  li    t1, 0x5A5A
  sw    t1, 0(s2)
  lw    t0, 0(s0)                # GPIO
  lw    t2, 0(s2)                # RAM
  EXPECT t2, 0x5A5A, 6

  li    a0, 0
exit:
  sw    a0, 0(s1)
done:
  j     done
