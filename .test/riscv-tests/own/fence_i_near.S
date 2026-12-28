#include "riscv_test.h"
#include "test_macros.h"
RVTEST_RV32U
RVTEST_CODE_BEGIN
 # the changed instruction stands directly behind fence.i
 li TESTNUM, 2
 la a1, 1f
 lw a2, new
 li a0, 0
 sw a2, 0(a1)
 fence.i
1: li a0, 1
 li t2, 2
 bne a0, t2, fail
 TEST_PASSFAIL
 .align 2
new: li a0, 2
RVTEST_CODE_END
RVTEST_DATA_BEGIN
RVTEST_DATA_END
