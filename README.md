# Single-cycle RV32I RISC-V CPU

A single-cycle RISC-V processor in Verilog that implements the 37 RV32I base
instructions. It comes with a self-checking testbench and a benchmark flow that
measures CPI, Fmax, critical path, area, power and execution time on three
implementation targets (Xilinx Artix-7, Intel Cyclone IV E, sky130 ASIC cells).

```
make test     # unit-test every RV32I instruction        -> 37/37 working, 162/162 cases
make run      # run rv32i_test.hex and dump the registers
make bench    # full benchmark: simulation + synthesis + report
```

## Architecture

Every instruction is fetched, decoded, executed and written back in one clock
cycle (CPI = 1). The design follows the Harris & Harris single-cycle
organisation, extended for the full RV32I set (all loads/stores, all six
branches, JALR, LUI, AUIPC).

```
riscv                 core: controller + datapath
├── controller        PCSrc / Jalr logic, branch condition from the ALU zero flag
│   ├── maindec       opcode -> RegWrite, ImmSrc, ALUSrc, MemWrite, ResultSrc, Branch, Jump, ALUOp
│   └── aludec        ALUOp, funct3, funct7[5] -> ALUControl
└── datapath
    ├── flopr         PC register (asynchronous reset to 0)
    ├── adder  x2     PC + 4, PC + imm
    ├── mux2   x2     PC select, ALU SrcB select
    ├── regfile       32 x 32, two asynchronous read ports, x0 reads 0
    ├── extend        I / S / B / J / U immediates
    └── alu           add sub and or xor slt sltu sll srl sra
imem                  512 x 32 instruction memory, asynchronous read, loads rv32i_test.hex
dmem                  64 x 32 data memory, byte/halfword/word access, sign/zero extension
```

`imem` and `dmem` sit outside the core. `tb.v` (and `bench/rtl/soc_top.v` for
synthesis) connect them to the core's `PC`/`Instr` and
`ALUResult`/`WriteData`/`ReadData` ports.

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

The ALU's zero flag decides branches. The ALU computes `sub` for beq/bne,
`slt` for blt/bge and `sltu` for bltu/bgeu. JALR's target is
`ALUResult & ~1`.

### Limitations

* ECALL, EBREAK and CSR instructions are not implemented. FENCE executes as a no-op.
* Data memory is 256 bytes (64 words). Addresses wrap, because only `addr[7:2]`
  is decoded. Instruction memory is 2 KB (512 words).
* Misaligned loads and stores are not trapped.

## Testbench (`tb.v`)

| mode | command | what it does |
|---|---|---|
| unit tests | `make test` | Runs each instruction in isolation. It seeds registers, memory and PC, executes one instruction, then compares the **whole** architectural state (x1-x31, all of dmem, PC). Wrong results and stray writes both fail. Prints WORKING/FAILING per instruction. |
| program | `make run` | Runs `rv32i_test.hex` (sum 1..10, call/return, store/load, `lui`+`addi`) until it halts at `j .`, then dumps the registers and memory |
| benchmark | `make bench-sim` | Runs the programs in `bench/programs/` and measures cycles, instructions, CPI/IPC and the instruction mix |

Results go to the console and to `rv32i_results.log`. Useful options:

```
make test ARGS=+verbose        # list passing cases too
make wave                      # dump tb.vcd and open GTKWave
make test SIM=modelsim         # ModelSim instead of Icarus (also: make gui SIM=modelsim)
```

## Benchmark results

From `make bench` (full report: [`logs/benchmark_report.txt`](logs/benchmark_report.txt),
how it works: [`bench/README.md`](bench/README.md)).

Workload: 5 programs, 25,999 instructions, **CPI = 1.000**.

| | Artix-7 (Vivado) | Cyclone IV E (Quartus) | sky130 HD (Yosys) |
|---|---|---|---|
| Fmax | 65.4 MHz | 37.9 MHz | 89.8 MHz¹ |
| Min clock period = latency | 15.3 ns | 26.4 ns | 11.1 ns |
| Throughput | 65.4 MIPS | 37.9 MIPS | 89.8 MIPS |
| Area | 1,420 LUTs (428 as RAM), 47 FFs | 5,449 LEs, 3,188 regs, 16 kbit M9K | 0.059 mm² core² |
| Power at Fmax | 105 mW | 158 mW | leakage only |
| Energy / instruction | 1.6 nJ | 4.2 nJ | n/a |
| All 5 programs | 398 µs | 686 µs | 289 µs |

¹ Logic synthesis only, with no wires: an optimistic bound. ² Core without
imem/dmem. The memories are mapped to flip-flops, where a real chip would use
SRAM macros.

The critical path is the load instruction: PC → instruction memory → register
file → ALU → data memory → result mux → register-file write. On the FPGAs,
60-80% of that delay is routing.

## Repository layout

```
*.v                    CPU (riscv.v is the core top)
tb.v                   testbench (unit tests, +run_hex, +bench)
rv32i_test.hex         demo program loaded by imem.v
Makefile               simulation, benchmark and synthesis targets
bench/                 benchmark programs, synthesis wrapper, tool scripts, report.py
logs/                  benchmark_report.txt and history.csv (other logs are not tracked)
```

## Requirements

* Simulation: [Icarus Verilog](https://steveicarus.github.io/iverilog/) 12+
  (`-g2012`), optionally GTKWave or ModelSim.
* Benchmarks: `riscv64-unknown-elf` binutils and Python 3.
* Synthesis (each one optional, pick with `BENCH_TARGETS`): Vivado,
  Quartus Prime Lite, Yosys + the sky130 PDK (`SKY130_LIB`).
