# 5-stage pipelined RV32I RISC-V CPU

A 5-stage pipelined RISC-V processor in Verilog that implements the 37 RV32I
base instructions, with forwarding, load-use stalls and branch/jump flushes.
It was converted step by step from a single-cycle CPU, which is kept frozen in
[`ref/single_cycle/`](ref/single_cycle) as the golden reference: every test
runs a program on both CPUs and requires all 31 registers and the data memory
to be identical. A benchmark flow measures CPI, Fmax, critical path, area,
power and execution time on three implementation targets (Xilinx Artix-7,
Intel Cyclone IV E, sky130 ASIC cells) and compares the result with the
single-cycle CPU.

```
make test     # 11 programs on the pipelined CPU vs the single-cycle CPU   -> ALL PASS, CPI 1.53
make run      # the same comparison for rv32i_test.hex
make bench    # full benchmark: simulation + synthesis + report (+ comparison table below)
```

## Architecture

Each instruction goes through five stages, one clock cycle each, with a
pipeline register between every two stages. Up to five instructions are in
the CPU at the same time. The design follows the Harris & Harris pipelined
organisation, extended for the full RV32I set (all loads/stores, all six
branches, JALR, LUI, AUIPC).

```
        IF               ID                    EX                   MEM            WB
 PC -> imem -[IF/ID]-> regfile read -[ID/EX]-> fwd muxes, ALU, -[EX/MEM]-> dmem -[MEM/WB]-> result mux,
       PC + 4          extend, decode          PC target,                                regfile write
                                               branch decision
```

| Stage | Hardware | Pipeline register after it | Bits |
|---|---|---|---|
| IF  | PC register (`flopenr`), PC + 4, PC mux, instruction memory | IF/ID `regD` (`flopenrc`): Instr, PC, PC + 4 | 96 |
| ID  | controller (main + ALU decoder), register file read, extend | ID/EX `regE` (`floprc`): RD1, RD2, ImmExt, PC, PC + 4, Rd, Rs1, Rs2 | 175 |
|     |  | ID/EX `regE_ctrl` (`floprc`): RegWrite, ResultSrc, MemWrite, ALUSrc, ALUControl, Branch, Jump, Jalr, funct3 | 16 |
| EX  | forwarding muxes, SrcB mux, ALU, PC + imm, branch unit | EX/MEM `regM`: ALUResult, WriteData, PC + 4, ImmExt, PCTarget, Rd | 165 |
|     |  | EX/MEM `regM_ctrl`: RegWrite, ResultSrc, MemWrite, funct3 | 8 |
| MEM | data memory | MEM/WB `regW`: ALUResult, ReadData, PC + 4, ImmExt, PCTarget, Rd | 165 |
|     |  | MEM/WB `regW_ctrl`: RegWrite, ResultSrc | 4 |
| WB  | result mux, register file write (RdW, RegWriteW, ResultW) | | |

Signals are named after the stage they belong to (`InstrD`, `RdE`,
`RegWriteM`, `ResultW`, ...). Control signals are decoded once in ID and ride
along in the pipeline registers to the stage that uses them.

### Hazards

| Hazard | Example | Solution | Cost |
|---|---|---|---|
| Result needed by the next instruction(s) | `add x1,..` then `sub x2,x1,..` | **Forwarding**: `ForwardAE/BE` select the value from MEM (`FwdM`) or WB (`ResultW`) instead of the register file | 0 cycles |
| Write and read of a register in the same cycle | WB writes `x1` while ID reads it | the register file **writes on the falling clock edge** | 0 cycles |
| Load followed by a use | `lw x1,0(x2)` then `add x3,x1,x4` | **Stall**: `StallF`/`StallD` freeze the PC and IF/ID, `FlushE` puts a bubble into ID/EX, then forward from WB | 1 cycle |
| Taken branch or jump (decided in EX) | `beq` taken, `jal`, `jalr` | **Predict not taken + flush**: `FlushD`/`FlushE` clear IF/ID and ID/EX | 2 cycles |

The hazard unit (`code/hazard.v`):

```
ForwardAE = 10 if Rs1E == RdM && RegWriteM && Rs1E != 0   (MEM first: newest value)
          = 01 if Rs1E == RdW && RegWriteW && Rs1E != 0
          = 00 otherwise                                  (ForwardBE: the same with Rs2E)
lwStall   = ResultSrcE == 001 (a load) && (Rs1D == RdE || Rs2D == RdE)
StallF = StallD = lwStall      FlushD = PCSrcE      FlushE = lwStall | PCSrcE
```

Two details specific to this design:

* `lui`, `auipc` and `jal`/`jalr` do not produce their result in the ALU (the
  result mux picks ImmExt, PC + imm or PC + 4). The MEM stage therefore
  forwards `FwdM`, the value the instruction will really write back, selected
  by `ResultSrcM`, instead of `ALUResultM`.
* `maindec` outputs 0 instead of `x` for don't-care signals, so the hazard
  unit (which looks at `ResultSrcE` of every instruction) never sees `x`.

### Modules

```
riscv                 core top: controller, branch unit, hazard unit, ID/EX..MEM/WB control registers, datapath
├── controller (c)    decode in ID
│   ├── maindec       opcode -> RegWrite, ImmSrc, ALUSrc, MemWrite, ResultSrc, Branch, Jump, ALUOp
│   └── aludec        ALUOp, funct3, funct7[5] -> ALUControl
├── branchunit (bu)   EX: branch condition (funct3E, Zero) -> PCSrc
├── hazard (hu)       forwarding, load-use stall, flush
└── datapath (dp)     PC register, IF/ID, register file, extend, ID/EX, forwarding muxes,
                      ALU, PC adders, EX/MEM, MEM/WB, FwdM and result muxes
building blocks       flopr, flopenr (enable), floprc (clear), flopenrc (enable + clear), mux2, mux3, adder
imem                  512 x 32 instruction memory, asynchronous read
dmem                  64 x 32 data memory, byte/halfword/word access, sign/zero extension
```

`imem` and `dmem` sit outside the core. The core's ports are `PC`/`Instr`
(fetch stage) and `ALUResult`/`WriteData`/`MemWrite`/`ReadData`/`MemFunct3`
(memory stage). `MemFunct3` is new compared to the single-cycle CPU: the data
memory needs the access width of the instruction in MEM, not of the one being
fetched.

### Control encodings

| ImmSrc | immediate | ResultSrc | written to rd | ALUControl | operation |
|---|---|---|---|---|---|
| `000` | I | `000` | ALUResult | `0000` | add |
| `001` | S | `001` | ReadData (loads) | `0001` | sub |
| `010` | B | `010` | PC + 4 (jal, jalr) | `0010` | and |
| `011` | J | `011` | ImmExt (lui) | `0011` | or |
| `100` | U | `100` | PC + imm (auipc) | `0100` | xor |
| | | | | `0101` | slt |
| | | | | `0110` | sll |
| | | | | `0111` | srl |
| | | | | `1000` | sra |
| | | | | `1001` | sltu |

The ALU's zero flag decides branches in EX. The ALU computes `sub` for
beq/bne, `slt` for blt/bge and `sltu` for bltu/bgeu. JALR's target is
`ALUResultE & ~1`.

### Limitations

* ECALL, EBREAK and CSR instructions are not implemented. FENCE executes as a no-op.
* No branch prediction: every taken branch and every jump costs 2 cycles.
* Data memory is 256 bytes (64 words). Addresses wrap, because only `addr[7:2]`
  is decoded. Instruction memory is 2 KB (512 words).
* Misaligned loads and stores are not trapped.

## Tests

`make test` (= `.test/compare.sh`) runs every program in `.test/programs/` on
the pipelined CPU and on the single-cycle reference, compares all 31 registers
and the data memory, and reports the CPI. It also prints every compiler
warning about `code/` (width mismatches, unconnected ports) and warns if the
PC ever becomes `x`.

| program | what it tests |
|---|---|
| `nohazard` | every instruction type, 3 nops between dependent instructions (no hazards at all) |
| `samecycle` | 2 nops: a register written in WB and read in ID in the same cycle |
| `forward` | dependent instructions back to back: forwarding from MEM and WB, x0, MEM-over-WB priority, store data, branch and jalr operands |
| `fwdupper` | `lui` / `auipc` results used by the next instruction (`FwdM`) |
| `loaduse` | a load followed immediately by a use: stall + forward, a bubble must not store |
| `branches` | branches and jumps with no nops after them: flushes, loops, call/return, load-use into a branch |
| `bench_*` | the five benchmark programs (sum, fib, fact, sort, bytes) |

```
make test                          # all programs
.test/compare.sh .test/programs/forward.hex
make wave                          # rv32i_test.hex on the pipelined CPU -> tb_compare.vcd in GTKWave
make test-ref                      # per-instruction unit tests on the single-cycle reference (.test/tb.v)
```

`.test/tb_blocks.v` unit-tests the pipeline register types and `mux3`.

## Benchmark results

How the numbers are measured: [`bench/README.md`](bench/README.md). The
benchmark programs run on the single-cycle reference (instruction count and
mix, which do not depend on the CPU) and on the pipelined CPU (clock cycles,
plus a full register and memory comparison). The section below, including the
comparison with the single-cycle CPU, is regenerated by `make bench` (or
`make bench-report`) each time, so it always matches the current CPU.

<!-- BENCH:START - generated by bench/scripts/report.py, edits here are overwritten -->
Generated 2026-11-01 20:08 by `make bench` (clock constraint 10 ns, `SYN_IMEM=ram`). Full report: [`logs/benchmark_report.txt`](logs/benchmark_report.txt).

Workload: 5 programs (sum, fib, fact, sort, bytes), 25,999 instructions, 39,932 cycles, **CPI = 1.536**, all results correct.

|  | Vivado<br>xc7a35tcpg236-1 | Quartus<br>EP4CE115F29C7 | Yosys<br>sky130 HD |
|---|---|---|---|
| Fmax | 81.9 MHz | 60.5 MHz | 94.4 MHz¹ |
| Min clock period | 12.2 ns | 16.5 ns | 10.6 ns |
| Latency (5 cycles) | 61.1 ns | 82.6 ns | 53.0 ns |
| Throughput | 53.3 MIPS | 39.4 MIPS | 61.4 MIPS |
| Area | 1,619 LUTs (428 as RAM), 672 FFs | 5,907 LEs, 3,813 regs, 16 kbit RAM | 0.086 mm² core² |
| Power at Fmax | 110 mW | 177 mW | leakage only |
| Energy / instruction | 2.1 nJ | 4.5 nJ | n/a |
| Execution time, all programs | 488 µs | 660 µs | 423 µs |

¹ Logic synthesis only, with no wires: an optimistic bound. ² Core without imem/dmem. The memories are mapped to flip-flops, where a real chip would use SRAM macros.

Critical path:

* **Vivado:** `dut/dp/regE/q_reg[4]/C` → `dut/dp/regE/q_reg[7]/D` (routing is 73% of the delay)
* **Quartus:** ID/EX register → hazard unit → forwarding mux → ALU → branch unit → Result/PCNext mux → PC register (routing is 60% of the delay)
* **Yosys:** `dut.dp.regE.q [80]` → `$auto$rtlil.cc:2609:MuxGate$290146` (35 gates, no wire delay)

### Single-cycle vs 5-stage pipelined

Same programs, tools and settings. The single-cycle results are frozen in [`logs/single_cycle/benchmark_report.json`](logs/single_cycle/benchmark_report.json) (measured 2026-10-28 04:22).

| | single-cycle | 5-stage pipelined | change |
|---|---|---|---|
| Instructions (all programs) | 25,999 | 25,999 | same programs |
| Clock cycles | 25,999 | 39,932 | 1.54x |
| CPI | 1.000 | 1.536 | 1.54x |
| **Vivado xc7a35tcpg236-1: Fmax** | 64.5 MHz | 81.9 MHz | **1.27x** |
| Vivado xc7a35tcpg236-1: latency of one instruction | 15.5 ns | 61.1 ns | 3.94x |
| Vivado xc7a35tcpg236-1: throughput | 64.5 MIPS | 53.3 MIPS | 0.83x |
| **Vivado xc7a35tcpg236-1: execution time, all programs** | 403 µs | 488 µs | **1.21x slower** |
| Vivado xc7a35tcpg236-1: area | 1,342 LUTs (428 as RAM), 47 FFs | 1,619 LUTs (428 as RAM), 672 FFs |  |
| Vivado xc7a35tcpg236-1: power at Fmax | 102 mW | 110 mW | 1.08x |
| Vivado xc7a35tcpg236-1: energy per instruction | 1.58 nJ | 2.06 nJ | 1.31x |
| **Quartus EP4CE115F29C7: Fmax** | 37.9 MHz | 60.5 MHz | **1.60x** |
| Quartus EP4CE115F29C7: latency of one instruction | 26.4 ns | 82.6 ns | 3.13x |
| Quartus EP4CE115F29C7: throughput | 37.9 MIPS | 39.4 MIPS | 1.04x |
| **Quartus EP4CE115F29C7: execution time, all programs** | 686 µs | 660 µs | **1.04x faster** |
| Quartus EP4CE115F29C7: area | 5,449 LEs, 3,188 regs, 16 kbit RAM | 5,907 LEs, 3,813 regs, 16 kbit RAM |  |
| Quartus EP4CE115F29C7: power at Fmax | 158 mW | 177 mW | 1.11x |
| Quartus EP4CE115F29C7: energy per instruction | 4.18 nJ | 4.48 nJ | 1.07x |
| **Yosys sky130 HD (no wires): Fmax** | 89.8 MHz | 94.4 MHz | **1.05x** |
| Yosys sky130 HD (no wires): latency of one instruction | 11.1 ns | 53.0 ns | 4.76x |
| Yosys sky130 HD (no wires): throughput | 89.8 MIPS | 61.4 MIPS | 0.68x |
| **Yosys sky130 HD (no wires): execution time, all programs** | 289 µs | 423 µs | **1.46x slower** |
| Yosys sky130 HD (no wires): area | 0.059 mm² core² | 0.086 mm² core² |  |
<!-- BENCH:END -->

### What the comparison shows (run of 2026-11-01)

* **The clock got faster on every target**, but far from 5×: Artix-7 64.5 →
  81.9 MHz (1.27×), Cyclone IV 37.9 → 60.5 MHz (1.60×), sky130 89.8 → 94.4 MHz
  (1.05×). The five stages are not balanced. One stage now limits the clock.
* **The new critical path is a loop inside the EX stage** (Quartus): ID/EX
  register → hazard unit (`Rs1E == RdM`) → forwarding mux → ALU → branch unit
  (`Zero` → `PCSrc`) → PC mux → PC register. Forwarding, the ALU and the branch
  decision all happen in one cycle, and the decision has to reach the PC before
  the next clock edge. Vivado's worst path is the same decision going the other
  way, through `FlushE` into the clear input of ID/EX. On the FPGAs most of the
  delay is still wires (73 % on Artix-7).
* **CPI went from 1.00 to 1.54.** Every taken branch or jump costs 2 cycles and
  every load-use 1 (15 % of the executed instructions are jumps and 13.5 % are
  branches). Execution time = instructions × CPI × clock period. So the
  pipelined CPU only wins where the clock gain is bigger than 1.54×:
  Cyclone IV (1.04× faster). Artix-7 (1.21× slower) and sky130 (1.46× slower)
  lose.
* **The price in hardware** is the pipeline registers: 625 more flip-flops and
  277 more LUTs on Artix-7.
* **Next experiments**, each measurable with `make bench`: shorten the EX loop
  (for example register `PCSrcE` and redirect the PC one cycle later: a 3-cycle
  branch penalty but a shorter path), lower the branch penalty with branch
  prediction, and balance the stages.

## Repository layout

```
code/*.v               the pipelined CPU (riscv.v is the core top)
ref/single_cycle/      the frozen single-cycle CPU: golden reference, do not edit
.test/compare.sh       main test: pipelined vs single-cycle on every program
.test/tb_compare.v     testbench used by compare.sh and the benchmarks
.test/programs/        test programs (.S source + .hex)
.test/tb.v             single-cycle testbench (unit tests, +run_hex, +bench), runs on ref/
.test/tb_blocks.v      unit tests for the flip-flop and mux building blocks
rv32i_test.hex         demo program loaded by imem.v (stays at the top: imem.v
                       reads it relative to the directory the simulator runs in)
Makefile               simulation, benchmark and synthesis targets
bench/                 benchmark programs, synthesis wrapper, tool scripts, report.py,
                       pipe_stats.py
logs/                  benchmark_report.txt and history.csv; logs/single_cycle/ holds
                       the frozen single-cycle results (other logs are not tracked)
```

## Requirements

* Simulation: [Icarus Verilog](https://steveicarus.github.io/iverilog/) 12+
  (`-g2012`), optionally GTKWave or ModelSim.
* Benchmarks: `riscv64-unknown-elf` binutils and Python 3.
* Synthesis (each one optional, pick with `BENCH_TARGETS`): Vivado,
  Quartus Prime Lite, Yosys + the sky130 PDK (`SKY130_LIB`).
