# Benchmarking the pipelined RV32I CPU

```
make bench          # everything: simulate benchmarks, synthesize on 3 targets, report
cat logs/benchmark_report.txt
```

The CPU sources (`code/*.v`) are used unchanged. `make bench` also regenerates
the results table in the top-level `README.md`, including a comparison with the
single-cycle CPU, whose results are frozen in `logs/single_cycle/`.

### How the pipelined CPU is measured

The instruction stream of a program (instruction count, mix, branches taken) does
not depend on the CPU, so each program runs twice:

1. on the frozen single-cycle CPU (`ref/single_cycle`) in `.test/tb.v`'s `+bench`
   mode: instructions retired, instruction mix, branches, result check;
2. on the pipelined CPU in `.test/tb_compare.v`: clock cycles until the program
   enters its final `j .` loop (+4 for the halt jump to drain to WB), and the final
   registers and data memory, which must equal the single-cycle CPU's.

`bench/scripts/pipe_stats.py` merges both into `logs/sim/<prog>.stats`.

## The two halves of the measurement

The iron law of performance:

```
Execution time = Instruction count  x  CPI  x  Clock period
                 '------- simulation -------'  '-- synthesis --'
```

* **Simulation** (Icarus, `make bench-sim`) runs real programs on the CPU and
  counts what happens each clock cycle: instructions retired, cycles, branches,
  and the dynamic instruction mix. This gives the instruction count, CPI and IPC.
  It is independent of the hardware target.
* **Synthesis + static timing analysis** (`make syn`) builds the CPU for real
  hardware and measures the longest register-to-register delay (the critical
  path). This sets the minimum clock period and Fmax. The same runs give area and
  power.
* **`report.py`** combines the two into execution time, MIPS, latency, throughput
  and energy.

## Metrics and where each comes from

| Metric | Definition | Source |
|---|---|---|
| Instruction count (IC) | instructions retired by a program | `logs/sim/<prog>.stats` |
| Cycles | clock edges from reset to halt | `logs/sim/<prog>.stats` |
| CPI / IPC | cycles / IC, IC / cycles (1.0 on a single-cycle CPU, > 1 on the pipeline: flushes and stalls) | sim |
| Critical path | longest flop-to-flop delay: start/end points, stages | `logs/<tool>/*critical_paths.rpt` |
| Minimum clock period Tmin | critical path + clock-to-Q + setup (= constraint - WNS) | STA |
| Fmax | 1 / Tmin, the highest frequency the CPU can run at | STA |
| Clock period / frequency used | any Tclk >= Tmin works; the report uses Tmin | |
| Latency | time one instruction spends in the CPU = stages x Tclk (5 cycles here, 1 on the single-cycle CPU) | derived |
| Throughput / MIPS | IPC x f / 10^6 instructions per second | derived |
| Execution time | cycles x Tclk, per program | derived |
| Area | LUTs/FFs (Artix-7), LEs/registers (Cyclone IV), um^2 / cells (sky130) | tool reports |
| Power | static + dynamic, scaled to Fmax; energy/instr = P / (IPC x f) | tool reports |

## Benchmark programs (`bench/programs/*.S`)

| program | what it stresses | result (a0) |
|---|---|---|
| `sum`   | tight ALU + branch loop | 5050 |
| `fib`   | recursive calls: jal/jalr, stack lw/sw | fib(15) = 610 |
| `fact`  | shift-and-add multiply (no MUL in RV32I) | 12! = 479001600 |
| `sort`  | bubble sort of 32 words: loads, stores, branches | 1 (sorted) |
| `bytes` | lb/sb/lhu byte and halfword copy + checksum | 0x00106ee0 |

Each program ends with `j .` (the testbench stops when the PC stops changing).
Its `# EXPECT xN 0xVALUE` line is checked after the run, so a wrong result
fails the benchmark. To add a program, drop `foo.S` into `bench/programs/` and run
`make bench BENCH_PROGS="sum fib fact sort bytes foo"`. Data memory is only 64
words (addresses 0x00-0xFF), and the stack must fit in it too.

## Implementation targets

| `make` target | tool | device / library | notes |
|---|---|---|---|
| `syn-vivado`  | Vivado 2025.1 | `VIVADO_PART=xc7a35tcpg236-1` | out-of-context, post-route timing |
| `syn-quartus` | Quartus 20.1 Lite | `QUARTUS_DEVICE=EP4CE115F29C7` | all ports virtual pins, slow 85C corner |
| `syn-yosys`   | Yosys 0.33 + ABC | sky130_fd_sc_hd tt 25C 1.8V | logic synthesis only, no placement or wires |

Common knobs: `CLK_PERIOD_NS` (the timing constraint, default 10 ns),
`TOGGLE_RATE` (vectorless power, default 12.5%), `SYN_IMEM`, `VIVADO_FLATTEN`.
A run is only redone when a source, script or knob changes. Use `make -B syn-vivado`
to force one.

### Why `SYN_IMEM=ram` is the default

`imem.v` loads `rv32i_test.hex` with `$readmemh`. A synthesis tool then treats
it as a constant ROM and folds the program into the decoder: instructions the
program never uses, and their ALU/shifter logic, are deleted. The CPU would look
smaller and faster than it is. `bench/rtl/soc_top.v` therefore uses
`bench/rtl/imem_load.v` by default. It has the same 512 x 32 asynchronous-read
memory plus a write port, so the program is unknown and the whole datapath is
kept. `SYN_IMEM=rom` synthesizes your real `imem.v` instead.

### Reading the numbers

* **FPGA vs ASIC.** On the FPGAs, 60-80% of the critical path is routing.
  The sky130 number from Yosys/ABC has no wires at all, so treat it as an
  optimistic lower bound.
* **Memories.** Vivado puts imem/dmem/register file in LUTRAM. Quartus moves the
  PC register into the M9K block RAM's address register for imem, and builds dmem
  and the register file from logic-element registers. Yosys maps every memory to
  flip-flops (about 90% of the sky130 area). A real chip would use SRAM macros, so
  the "CPU core without imem/dmem" line is the meaningful ASIC area.
* **Power** is vectorless (default toggle rate, "Low/Medium" confidence).
  Dynamic power is reported at the constraint frequency and scaled linearly to
  Fmax. Yosys gives leakage only.
* **Vivado per-instance utilization** is approximate with the default
  `-flatten_hierarchy rebuilt`, because logic moves across instances. Run
  `make syn-vivado VIVADO_FLATTEN=none` for an exact per-module split, at a
  slight cost in Fmax.
* The constraint (`CLK_PERIOD_NS=10`) is deliberately tighter than the CPU can
  meet, so the tools optimize hard. A negative WNS is expected, and Fmax is
  computed from it.

## Results

The benchmark programs run on the single-cycle CPU to count instructions and
their mix (those depend only on the program), and on the pipeline to count
clock cycles. A run only counts if the pipeline ends with exactly the same
registers and memory. After that, synthesis measures Fmax, area and power on
three targets. The details are in [`bench/README.md`](README.md). The
section below is rewritten by `make bench` every time, so it always matches the
current design.

<!-- BENCH:START - generated by bench/scripts/report.py, edits here are overwritten -->
Generated 2026-11-04 19:13 by `make bench` (clock constraint 10 ns, `SYN_IMEM=ram`). Full report: [`logs/benchmark_report.txt`](../logs/benchmark_report.txt).

Workload: 5 programs (sum, fib, fact, sort, bytes), 25,999 instructions, 39,932 cycles, **CPI = 1.536**, all results correct.

|  | Vivado<br>xc7a35tcpg236-1 | Quartus<br>EP4CE115F29C7 | Yosys<br>sky130 HD |
|---|---|---|---|
| Fmax | 73.4 MHz | 58.9 MHz | 73.9 MHz¹ |
| Min clock period | 13.6 ns | 17.0 ns | 13.5 ns |
| Latency (5 cycles) | 68.1 ns | 84.9 ns | 67.6 ns |
| Throughput | 47.8 MIPS | 38.4 MIPS | 48.1 MIPS |
| Area | 2,110 LUTs (428 as RAM), 819 FFs | 6,490 LEs, 3,954 regs, 16 kbit RAM | 0.211 mm² core² |
| Power at Fmax | 112 mW | 184 mW | leakage only |
| Energy / instruction | 2.4 nJ | 4.8 nJ | n/a |
| Execution time, all programs | 544 µs | 678 µs | 540 µs |

¹ Logic synthesis only, with no wires: an optimistic bound. ² Core without imem/dmem. The memories are mapped to flip-flops, where a real chip would use SRAM macros.

Critical path:

* **Vivado:** `dut/dp/regE/q_reg[6]/C` → `dut/dp/regM/q_reg[144]/D` (routing is 39% of the delay)
* **Quartus:** ID/EX register → hazard unit → forwarding mux → Result/PCNext mux → EX/MEM register (routing is 40% of the delay)
* **Yosys:** `dut.dp.regE.q [6]` → `$abc$271553$flatten\dut.\dp.\regM.$0\q[164:0][164]` (75 gates, no wire delay)

### Single-cycle vs 5-stage pipelined RV32IM

Same programs, tools and settings. The single-cycle results are frozen in [`logs/single_cycle/benchmark_report.json`](../logs/single_cycle/benchmark_report.json) (measured 2026-10-28 04:22).

| | single-cycle | 5-stage pipelined RV32IM | change |
|---|---|---|---|
| Instructions (all programs) | 25,999 | 25,999 | same programs |
| Clock cycles | 25,999 | 39,932 | 1.54x |
| CPI | 1.000 | 1.536 | 1.54x |
| **Vivado xc7a35tcpg236-1: Fmax** | 64.5 MHz | 73.4 MHz | **1.14x** |
| Vivado xc7a35tcpg236-1: latency of one instruction | 15.5 ns | 68.1 ns | 4.39x |
| Vivado xc7a35tcpg236-1: throughput | 64.5 MIPS | 47.8 MIPS | 0.74x |
| **Vivado xc7a35tcpg236-1: execution time, all programs** | 403 µs | 544 µs | **1.35x slower** |
| Vivado xc7a35tcpg236-1: area | 1,342 LUTs (428 as RAM), 47 FFs | 2,110 LUTs (428 as RAM), 819 FFs |  |
| Vivado xc7a35tcpg236-1: power at Fmax | 102 mW | 112 mW | 1.10x |
| Vivado xc7a35tcpg236-1: energy per instruction | 1.58 nJ | 2.35 nJ | 1.49x |
| **Quartus EP4CE115F29C7: Fmax** | 37.9 MHz | 58.9 MHz | **1.55x** |
| Quartus EP4CE115F29C7: latency of one instruction | 26.4 ns | 84.9 ns | 3.22x |
| Quartus EP4CE115F29C7: throughput | 37.9 MIPS | 38.4 MIPS | 1.01x |
| **Quartus EP4CE115F29C7: execution time, all programs** | 686 µs | 678 µs | **1.01x faster** |
| Quartus EP4CE115F29C7: area | 5,449 LEs, 3,188 regs, 16 kbit RAM | 6,490 LEs, 3,954 regs, 16 kbit RAM |  |
| Quartus EP4CE115F29C7: power at Fmax | 158 mW | 184 mW | 1.16x |
| Quartus EP4CE115F29C7: energy per instruction | 4.18 nJ | 4.80 nJ | 1.15x |
| **Yosys sky130 HD (no wires): Fmax** | 89.8 MHz | 73.9 MHz | **0.82x** |
| Yosys sky130 HD (no wires): latency of one instruction | 11.1 ns | 67.6 ns | 6.07x |
| Yosys sky130 HD (no wires): throughput | 89.8 MIPS | 48.1 MIPS | 0.54x |
| **Yosys sky130 HD (no wires): execution time, all programs** | 289 µs | 540 µs | **1.87x slower** |
| Yosys sky130 HD (no wires): area | 0.059 mm² core² | 0.211 mm² core² |  |
<!-- BENCH:END -->

### The M extension: what it costs and what it buys (run of 2026-11-04)

The table above measures the five assembly benchmarks, which are plain RV32I and
never multiply in hardware. So it shows only the cost of M. Before the M
extension, the same pipeline and the same programs gave (run of 2026-11-01):

| | Vivado (Artix-7) | Quartus (Cyclone IV) | Yosys (sky130) |
|---|---|---|---|
| Fmax without M | 81.9 MHz | 60.5 MHz | 94.4 MHz |
| Fmax with M | 73.4 MHz | 58.9 MHz | 73.9 MHz |
| Area without M | 1,619 LUTs, 672 FFs | 5,907 LEs | 0.086 mm² |
| Area with M | 2,110 LUTs, 819 FFs, 4 DSP48 | 6,490 LEs + embedded multipliers | 0.211 mm² |

The clock drops because the new critical path runs through the multiplier:
ID/EX register, forwarding mux, the 33 × 33 multiply in DSP blocks, the result
mux, EX/MEM register. The divider is not on it, because it works one bit per
cycle (a divider that finished in one cycle took the Artix-7 down to 9.9 MHz).
sky130 pays the most, since there the multiplier is built from standard cells and
more than doubles the core area. The cycle counts of RV32I programs do not
change at all: an RV32I program never uses the new hardware.

What M buys shows up in C programs built with `-march=rv32im`. Here is the
execution time on the Artix-7: the rv32i build on the pipeline without M (81.9
MHz) against the rv32im build on the pipeline with M (73.4 MHz). The cycles are
from `make c`.

| Program | Without M (rv32i) | With M (rv32im) | Faster |
|---|---|---|---|
| `sum10` | 474 cycles, 5.8 µs | 404 cycles, 5.5 µs | 1.05× |
| `strings` | 1,439 cycles, 17.6 µs | 1,425 cycles, 19.4 µs | 0.90× |
| `sort` | 5,576 cycles, 68.1 µs | 4,640 cycles, 63.2 µs | 1.08× |
| `fib` | 3,285 cycles, 40.1 µs | 2,523 cycles, 34.4 µs | 1.17× |
| `factorial` | 11,298 cycles, 138.0 µs | 5,446 cycles, 74.2 µs | 1.86× |
| `primes` | 26,558 cycles, 324.4 µs | 12,226 cycles, 166.6 µs | 1.95× |
| `opcost` | 43,841 cycles, 535.5 µs | 10,868 cycles, 148.1 µs | 3.62× |
| `matmul` | 91,423 cycles, 1116.7 µs | 25,280 cycles, 344.6 µs | 3.24× |

Programs that multiply and divide a lot get two to three and a half times
faster, even with the slower clock. `strings` does almost no arithmetic, so it
only feels the slower clock and ends up about 10 % slower. Whether M is worth
it depends on the software. For C code in general it is, which is why almost
every RISC-V core that runs C has it.

### What the numbers say (run of 2026-11-01)

The pipeline did raise the clock on every target: 64.5 to 81.9 MHz on the
Artix-7, 37.9 to 60.5 MHz on the Cyclone IV and 89.8 to 94.4 MHz on sky130. That
is nowhere near five times faster, because the five stages are far from equal
and the slowest one sets the clock.

The slowest stage is EX, and the reason shows up in the critical path. In one
cycle the pipeline has to compare register numbers in the hazard unit, pick a
forwarded value, run the ALU, decide the branch and get that decision back to
the PC register (Quartus) or to the flush input of ID/EX (Vivado). On the FPGAs
most of that time is spent in wiring, 73 % of it on the Artix-7.

At the same time the CPI went from 1.00 to 1.54. Taken branches and jumps cost
two cycles each and load-use one, and these programs are full of loops and
function calls (15 % of the executed instructions are jumps and 13.5 % are
branches). Execution time is instructions × CPI × clock period, so the pipeline
only comes out ahead where its clock gain beats 1.54×. That happens on the
Cyclone IV, which ends up 1.04× faster. The Artix-7 build is 1.21× slower and
sky130 1.46× slower.

The extra hardware is mostly the pipeline registers: 625 more flip-flops and 277
more LUTs on the Artix-7.

Branch prediction is the obvious next lever. 88 % of the lost cycles are
flushes, so cutting those down pays off on every target.

## Files

```
bench/programs/*.S          benchmark programs (with # EXPECT lines)
bench/rtl/soc_top.v         synthesis top: riscv + imem + dmem
bench/rtl/imem_load.v       loadable instruction memory (SYN_IMEM=ram)
bench/scripts/mkhex.py      ELF -> $readmemh hex with disassembly comments
bench/scripts/vivado.tcl    Vivado flow       bench/scripts/quartus*.tcl  Quartus flow
bench/scripts/yosys_sky130.tcl  Yosys flow    bench/scripts/report.py     report generator

build/programs/             .o .elf .dis .hex for each program
build/<tool>/               tool working directories (projects, netlists)
logs/sim/<prog>.log         per-program console log (mix, registers, result check)
logs/sim/<prog>.stats       key=value numbers for report.py
logs/<tool>/                tool log + timing / utilization / power reports
logs/benchmark_report.txt   the combined report  (.json: same data, machine readable)
logs/history.csv            one line per target per report run, to track changes
bench/README.md             this file: its results section (between the BENCH:START/END markers) is regenerated
```
