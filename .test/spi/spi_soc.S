# spi_soc.S - the SPI master inside the soc (step 11b-1): loads and stores at 0x1000_4000
#
# The testbench wires MOSI back to MISO (a loop-back wire, like JB pin 2 to pin 3 on the
# board), so every byte sent comes back. Checks itself and reports through EXIT
# (0x1000_0004): 0 = every test passed, n = test n failed.
# Run it with .test/run_soc_spi.sh (make test-soc-spi).

.macro EXPECT reg, val, n      # if (reg != val) exit(n)
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.macro XFER byte, n            # send a byte, wait while BUSY, a0 = the byte received
  li    t1, \byte
  sw    t1, 0(s0)              # DATA: start
  li    t5, 2000
98:
  lw    t0, 4(s0)              # STATUS
  andi  t0, t0, 1
  beqz  t0, 97f
  addi  t5, t5, -1
  bnez  t5, 98b
  li    a0, \n                 # BUSY never went back to 0
  j     exit
97:
  lw    a0, 0(s0)              # DATA: the byte that came back
.endm

.globl _start
_start:
  li    s0, 0x10004000           # the SPI page
  li    s1, 0x10000004           # EXIT (testbench, io page)
  li    s2, 0x00010000           # RAM

  # 1. after reset: CTRL = 0x1800 (mode 0, DIV 24), CS = 1, STATUS = 0
  #    (and not the testbench's io_rdata, 0xDEADBEEF)
  lw    t0, 8(s0)
  EXPECT t0, 0x1800, 1
  lw    t0, 12(s0)
  EXPECT t0, 1, 1
  lw    t0, 4(s0)
  EXPECT t0, 0, 1

  # 2. CTRL and CS are writable through the soc
  li    t1, 0x0100               # mode 0, DIV = 1: an edge every 2 cycles
  sw    t1, 8(s0)
  lw    t0, 8(s0)
  EXPECT t0, 0x0100, 2
  sw    zero, 12(s0)             # CS low: select
  lw    t0, 12(s0)
  EXPECT t0, 0, 2

  # 3. one byte in each mode through the loop-back wire. The mode is changed only while
  #    CS is high: changing CPOL flips the resting level of SCLK, and with the device
  #    selected that would be one extra clock edge.
  XFER  0xA6, 3
  EXPECT a0, 0xA6, 3
  li    t2, 1
  sw    t2, 12(s0)               # deselect
  li    t1, 0x0101               # mode 1
  sw    t1, 8(s0)
  sw    zero, 12(s0)             # select
  XFER  0x3C, 3
  EXPECT a0, 0x3C, 3
  sw    t2, 12(s0)
  li    t1, 0x0102               # mode 2
  sw    t1, 8(s0)
  sw    zero, 12(s0)
  XFER  0x81, 3
  EXPECT a0, 0x81, 3
  sw    t2, 12(s0)
  li    t1, 0x0103               # mode 3
  sw    t1, 8(s0)
  sw    zero, 12(s0)
  XFER  0x5B, 3
  EXPECT a0, 0x5B, 3

  # 4. deselect; back to mode 0 so SCLK rests low
  li    t1, 1
  sw    t1, 12(s0)
  li    t1, 0x0100
  sw    t1, 8(s0)

  # 5. RAM and the SPI side by side
  li    t1, 0x5A5A
  sw    t1, 0(s2)
  lw    t0, 0(s0)                # DATA still holds the last byte
  EXPECT t0, 0x5B, 5
  lw    t0, 0(s2)
  EXPECT t0, 0x5A5A, 5

  li    a0, 0
exit:
  sw    a0, 0(s1)
done:
  j     done
