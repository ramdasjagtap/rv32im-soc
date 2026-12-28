#include "riscv_test.h"
#include "test_macros.h"
RVTEST_RV32U
RVTEST_CODE_BEGIN
 la a1,k
 li a2,0x11223344
 TEST_CASE(2, a0, 0x9a345644, sb a2,0(a1); lw a0,0(a1))
 TEST_CASE(3, a0, 0x9a344444, sb a2,1(a1); lw a0,0(a1))
 TEST_CASE(4, a0, 0x9a444444, sb a2,2(a1); lw a0,0(a1))
 TEST_CASE(5, a0, 0x44444444, sb a2,3(a1); lw a0,0(a1))
 TEST_CASE(6, a0, 0x44443344, sh a2,0(a1); lw a0,0(a1))
 TEST_CASE(7, a0, 0x33443344, sh a2,2(a1); lw a0,0(a1))
 TEST_CASE(8, a0, 0x11223344, sw a2,0(a1); lw a0,0(a1))
 TEST_CASE(9, a0, 0x55667788, lw a0,4(a1))
 TEST_PASSFAIL
 .align 2
k: .word 0x9a345678, 0x55667788
RVTEST_CODE_END
RVTEST_DATA_BEGIN
RVTEST_DATA_END
