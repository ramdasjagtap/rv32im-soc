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
README.md (top level)       results section between the BENCH:START/END markers
```
