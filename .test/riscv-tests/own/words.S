#include "riscv_test.h"
#include "test_macros.h"
RVTEST_RV32U
RVTEST_CODE_BEGIN
 TEST_CASE(2, a0, 0x12345678, lui a0,%hi(k); lw a0,%lo(k)(a0))
 TEST_CASE(3, a0, 0xcafebabe, la a1,k; lw a0,4(a1))
 TEST_CASE(4, a0, 0x0badf00d, la a1,k; li a2,0x0badf00d; sw a2,4(a1); lw a0,4(a1))
 TEST_PASSFAIL
 .align 2
k: .word 0x12345678, 0xcafebabe
RVTEST_CODE_END
RVTEST_DATA_BEGIN
RVTEST_DATA_END
