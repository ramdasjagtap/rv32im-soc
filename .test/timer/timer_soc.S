# timer_soc.S - the timer inside the soc (step 9d-2): loads and stores at 0x1000_2000
#
# Checks itself and reports through the EXIT register (0x1000_0004):
#   0 = every test passed, n = test n failed.
# Run it with .test/run_soc_timer.sh (make test-soc-timer).

.macro EXPECT reg, val, n      # if (reg != val) exit(n)
  li    t6, \val
  beq   \reg, t6, 99f
  li    a0, \n
  j     exit
99:
.endm

.globl _start
_start:
  li    s0, 0x10002000           # the timer page
  li    s1, 0x10000004           # EXIT (testbench)
  li    s2, 0x00010000           # RAM

  # 1. mtime counts: two loads back to back differ by exactly 1
  lw    t0, 0(s0)
  lw    t1, 0(s0)
  sub   t2, t1, t0
  EXPECT t2, 1, 1

  # 2. the loads really come from the timer: mtime is small but not 0, so it is
  #    neither the testbench's io_rdata (0xDEADBEEF) nor "nothing answered" (0)
  lw    t0, 0(s0)
  beqz  t0, 1f
  li    t1, 100000
  bltu  t0, t1, 2f
1:
  li    a0, 2
  j     exit
2:

  # 3. mtime high half is 0
  lw    t0, 4(s0)
  EXPECT t0, 0, 3

  # 4. mtimecmp resets to all ones
  lw    t0, 8(s0)
  EXPECT t0, 0xFFFFFFFF, 4
  lw    t0, 12(s0)
  EXPECT t0, 0xFFFFFFFF, 4

  # 5. mtimecmp is writable through the soc
  li    t1, 0x12345678
  sw    t1, 8(s0)
  li    t1, 0x9A
  sw    t1, 12(s0)
  lw    t0, 8(s0)
  EXPECT t0, 0x12345678, 5
  lw    t0, 12(s0)
  EXPECT t0, 0x9A, 5

  # 6. RAM and the timer side by side: a RAM store between timer accesses
  li    t1, 0x5A5A
  sw    t1, 0(s2)
  lw    t0, 0(s0)                # timer
  lw    t2, 0(s2)                # RAM
  EXPECT t2, 0x5A5A, 6

  li    a0, 0
exit:
  sw    a0, 0(s1)
done:
  j     done
