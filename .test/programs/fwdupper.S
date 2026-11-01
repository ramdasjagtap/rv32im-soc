# fwdupper.S - step 4b test: forwarding the result of lui and auipc.
#
# In this CPU, lui and auipc do NOT compute their result in the ALU: the
# result mux picks ImmExt (lui) or PCTarget (auipc) in write back. So when
# the very next instruction needs that result, forwarding ALUResultM gives
# the wrong value. The MEM stage must forward the value the instruction will
# really write (FwdM), chosen by ResultSrcM.

.macro S2
  nop
  nop
.endm

.globl _start
_start:
  lui   x1, 0x12345
  addi  x2, x1, 0x678       # lui result from MEM   -> x2 = 0x12345678
  lui   x3, 0xABCDE
  nop
  addi  x4, x3, 1           # lui result from WB    -> x4 = 0xABCDE001
  auipc x5, 0
  addi  x6, x5, 4           # auipc result from MEM -> x6 = address + 4
  auipc x7, 1
  nop
  sub   x8, x7, x5          # auipc result from WB
  lui   x9, 1
  add   x10, x9, x9         # both inputs from MEM
  addi  x11, x0, 64
  lui   x12, 0x55555
  sw    x12, 0(x11)         # lui result forwarded as store data
  S2
halt:
  j     halt
  S2
