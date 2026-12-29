# The CPU and the microcontroller around it

This folder is the design: the core (`riscv.v`, with `datapath.v`, `controller.v`, `hazard.v`, `muldiv.v`, `divider.v`, ...) and the SoC around it (`soc.v`). The frozen single-cycle version it started from is in [`../ref/single_cycle/`](../ref/single_cycle).

| Files | What |
|---|---|
| `riscv.v`, `datapath.v`, `controller.v`, `maindec.v`, `aludec.v`, `branchunit.v`, `hazard.v` | the core |
| `alu.v`, `muldiv.v`, `divider.v`, `regfile.v`, `extend.v`, `adder.v`, `mux2.v`, `mux3.v`, `flop*.v` | its parts |
| `csr.v` | control and status registers, traps, interrupts |
| `soc.v`, `addr_decoder.v` | the microcontroller: memories, devices, and the bus that the CPU and the DMA share |
| `imem.v` | program memory, 64 KB block RAM: one port fetches, the other one serves loads and stores |
| `dmem.v`, `dmem_lane.v` | data memory, 64 KB block RAM in four lanes of one byte each |
| `uart.v`, `uart_tx.v`, `uart_rx.v`, `timer.v`, `gpio.v`, `spi.v`, `i2c.v`, `i2c_master.v`, `pwm.v`, `adc.v` | the devices |
| `intc.v` | the interrupt controller |
| `dma.v` | copies bytes without the CPU |

This page explains how the core works. How to use the devices, with every register, is in the
[datasheet](../docs/DATASHEET.md).

## How the pipeline works

![The five-stage pipelined datapath](../docs/img/pipeline_datapath.png)

An instruction moves through five stages, one per clock cycle:

* **IF** fetches it from instruction memory and works out PC + 4.
* **ID** decodes it, reads the two source registers and builds the immediate.
* **EX** runs the ALU, computes branch targets and decides whether a branch is taken.
* **MEM** reads or writes data memory.
* **WB** writes the result back into the register file.

Between every two stages sits a pipeline register, the tall yellow bars in the
picture. While one instruction is in EX, the next one is already in ID and the
one after that is being fetched, so up to five instructions are in flight at
once.

Everything an instruction will need later travels with it through these
registers: its operands, its destination register, its PC and its control
signals. The control unit decodes each instruction only once, in ID, and the
decisions ride along (the green dashed line) until the stage that uses them.
Signals carry a suffix for the stage they belong to (`InstrD`, `RdE`,
`ResultW`), which makes it easy to spot when something is read from the wrong
stage.

| Pipeline register | Holds | Width |
|---|---|---|
| IF/ID `regD` (`flopenrc`) + `regD_valid` | PC, PC + 4; the instruction itself sits in the output register of `imem` | 64 + 1 bits |
| ID/EX `regE` (`flopenrc`) + `regE_ctrl` | both register values, immediate, PC, PC + 4, rd, rs1, rs2, and all control signals | 175 + 23 bits |
| EX/MEM `regM` + `regM_ctrl` | ALU result, store data, PC + 4, immediate, branch target, rd, memory and write-back control | 165 + 9 bits |
| MEM/WB `regW` + `regW_ctrl` | ALU result, PC + 4, immediate, branch target, rd, write-back control; the loaded data sits in the output register of `dmem` | 133 + 5 bits |

Block RAM gives its data one clock after the address. Its output register therefore takes the place of
a pipeline register, and nothing has to wait. `ValidD` marks a real instruction in ID: after a flush it is 0,
and ID sees a bubble instead of what the memory shows.

### When instructions get in each other's way

![Forwarding, a load-use stall and a branch flush](../docs/img/hazards.png)

Overlapping instructions causes three kinds of trouble, and the hazard unit
(`code/hazard.v`) deals with each one:

* **A result that is needed right away.** The value usually exists already, just
  not in the register file yet. The hazard unit notices that an instruction in
  EX reads a register that an older instruction in MEM or WB is about to write,
  and the forwarding muxes in front of the ALU take the value from there. This
  costs nothing.
* **A load followed by its use.** Load data only comes out of memory at the end
  of MEM, which is too late to forward into the very next instruction. That
  instruction waits one cycle in ID while a bubble goes down the pipe, and then
  picks up the value by forwarding. One cycle lost.
* **A taken branch or a jump.** Fetch keeps going while the branch is still on
  its way to EX, so by the time the decision is made two wrong instructions are
  already inside. They are thrown out (flushed) and fetch restarts at the
  target. Two cycles lost.

Two smaller tricks complete the picture. The register file writes on the
falling clock edge, so an instruction in ID can read a value that WB writes in
the same cycle. And because `lui`, `auipc`, `jal` and `jalr` do not get their
result from the ALU, the MEM stage forwards `FwdM`, the value the instruction
will really write back, instead of the raw ALU output.

```
ForwardAE = 10 if Rs1E == RdM and RegWriteM and Rs1E != 0    (newest value first)
          = 01 if Rs1E == RdW and RegWriteW and Rs1E != 0
          = 00 otherwise                                     (ForwardBE: the same with Rs2E)
lwStall   = (instruction in EX is a load) and (Rs1D == RdE or Rs2D == RdE)
divStall  = (instruction in EX is a divide) and it is not done
StallF = StallD = lwStall or divStall, unless there is a trap or mret        StallE = divStall
FlushD = PCSrcE or trap or mret     FlushE = lwStall or FlushD     FlushM = divStall or trap
```

### Where everything lives

![The microcontroller around the core](../docs/img/ds_block_diagram.svg)

The core (`code/riscv.v`) holds the controller, the branch unit, the hazard unit
and the datapath. The memories sit outside it, in `soc.v`. The core talks to
instruction memory through `PC` and `Instr`, and to data memory through
`ALUResult`, `WriteData`, `MemWrite`, `MemFunct3` and `ReadData`. `MemFunct3` is
the one port the single-cycle CPU did not need: data memory has to know the
access width (byte, half, word) of the instruction that is in MEM right now,
not of the one being fetched.

### Data memory: four byte lanes

A word is spread over four small memories, `lane0` to `lane3`, and each one has its own row number. A `lw`
from address 1 needs bytes 1 to 4: lanes 1, 2 and 3 read row 0, and lane 0 reads row 1, all in the same
clock. The bytes then come out in a rotated order, and `dmem.v` turns them back. That is why misaligned loads
and stores work in data memory, and cost no extra clock. The second port of every lane belongs to the DMA.

Program memory can be loaded and stored too, but only at aligned addresses. A program that changes its own
code needs `fence.i` afterwards: the pipeline treats it as a jump to the next instruction, so the two
instructions that were fetched too early are thrown away and fetched again.

### Control encodings

| ImmSrc | immediate | ResultSrc | written to rd | ALUControl | operation |
|---|---|---|---|---|---|
| `000` | I | `000` | ALUResult | `0000` | add |
| `001` | S | `001` | ReadData (loads) | `0001` | sub |
| `010` | B | `010` | PC + 4 (jal, jalr) | `0010` | and |
| `011` | J | `011` | ImmExt (lui) | `0011` | or |
| `100` | U | `100` | PC + imm (auipc) | `0100` | xor |
| `111` | the number 4 (fence, fence.i) | | | `0101` | slt |
| | | | | `0110` | sll |
| | | | | `0111` | srl |
| | | | | `1000` | sra |
| | | | | `1001` | sltu |

Branches are decided from the ALU's zero flag: the ALU subtracts for beq and
bne, and does `slt` or `sltu` for the other four. The jalr target is
`ALUResultE & ~1`.

### What it can't do

* No branch prediction. Every taken branch and every jump costs two cycles.
* Misaligned loads and stores work in data memory only. In program memory and in the devices they give a wrong
  result without a message.
* Not every invalid instruction is caught.
* The full list is in the [datasheet](../docs/DATASHEET.md#10-limits-you-should-know).
