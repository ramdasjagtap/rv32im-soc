# A RISC-V CPU, from single cycle to running C on an FPGA

A RISC-V processor written in Verilog: a five-stage pipelined **RV32IM** core
(forwarding, load-use stalls, branch flushes, multiply and an iterative divider), inside a
small SoC with a 16 KB data memory, an address decoder and a UART. It runs C programs
without an operating system, in simulation and on a **PYNQ-Z2** board, and a bootloader
loads new programs over the serial line.

The single-cycle CPU it started from is frozen in [`ref/single_cycle/`](ref/single_cycle)
and is the golden reference: every test runs the same program on both CPUs and compares
the final registers and memory, bit for bit.

## Start here

```
make test                      the pipeline against the single-cycle reference (all programs)
make c                         every C program in sw/examples, on both CPUs and on the SoC
make test-m test-uart test-boot   more unit tests (see "Testing" below and the Makefile header)
make fpga PROG=fib             a bitstream with fib.c inside, for the PYNQ-Z2
make fpga-boot && make load PROG=fib   one bitstream with the bootloader, programs over the UART
make bench                     simulation + synthesis + report (refreshes the tables below)
```

| Where | What |
|---|---|
| [`code/`](code) | the CPU (`riscv.v`) and the SoC around it (`soc.v`, `uart.v`, `addr_decoder.v`, ...) |
| [`ref/single_cycle/`](ref/single_cycle) | the frozen single-cycle CPU, the reference |
| [`.test/`](.test) | testbenches and test programs (`make test-*`) |
| [`sw/`](sw) | C runtime, examples, build script, `load.py` ([`sw/README.md`](sw/README.md)) |
| [`boot/`](boot) | the bootloader (`boot.c`) and its packet format |
| [`fpga/`](fpga) | PYNQ-Z2 top level, pin constraints, Vivado scripts |
| [`bench/`](bench), [`logs/`](logs) | benchmark flow and its results |
| [`courses/`](courses) | the narrated video courses: Manim sources, reading scripts, subtitles |
| [`docs/`](docs) | figures for this README |

## How this repository is maintained

* **`main` is always the current, working project.** Every test passes on it.
* New work happens on a short-lived branch (`feat/<topic>` or `fix/<topic>`), is tested,
  merged into `main`, and the branch is deleted.
* **Milestones are tags**, so any earlier state can be checked out:

  | Tag | State |
  |---|---|
  | `v1-pipeline` | five-stage pipelined RV32I, benchmarked |
  | `v2-soc` | SoC: 16 KB dmem, address decoder |
  | `v3-rv32im` | M extension: multiplier, iterative divider |
  | `v4-uart` | UART in the SoC |
  | `v5-fpga` | PYNQ-Z2 bitstream; fib runs on the board |
  | `v6-bootloader` | bootloader, programs over the UART |

  `git checkout v3-rv32im` shows the CPU as it was then. The branches used before this
  layout are kept as `archive/<branch>` tags. [`CHANGELOG.md`](CHANGELOG.md) lists the changes.
* GitHub Actions runs the simulation tests on every push ([`.github/workflows/tests.yml`](.github/workflows/tests.yml)).
* Rendered course videos are not in git: they are on the course page (see `courses/`).

## How the pipeline works

![The five-stage pipelined datapath](docs/img/pipeline_datapath.png)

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
| IF/ID `regD` (`flopenrc`) | instruction, PC, PC + 4 | 96 bits |
| ID/EX `regE` (`floprc`) + `regE_ctrl` | both register values, immediate, PC, PC + 4, rd, rs1, rs2, and all control signals | 175 + 16 bits |
| EX/MEM `regM` + `regM_ctrl` | ALU result, store data, PC + 4, immediate, branch target, rd, memory and write-back control | 165 + 8 bits |
| MEM/WB `regW` + `regW_ctrl` | ALU result, loaded data, PC + 4, immediate, branch target, rd, write-back control | 165 + 4 bits |

### When instructions get in each other's way

![Forwarding, a load-use stall and a branch flush](docs/img/hazards.png)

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
StallF = StallD = lwStall     FlushD = PCSrcE     FlushE = lwStall or PCSrcE
```

### Where everything lives

![Modules of the core and the SoC wrapper](docs/img/soc_modules.png)

The core (`code/riscv.v`) holds the controller, the branch unit, the hazard unit
and the datapath. The memories sit outside it. For synthesis they are wired up
in `bench/rtl/soc_top.v`, and in simulation by the testbench. The core talks to
instruction memory through `PC` and `Instr`, and to data memory through
`ALUResult`, `WriteData`, `MemWrite`, `MemFunct3` and `ReadData`. `MemFunct3` is
the one port the single-cycle CPU did not need: data memory has to know the
access width (byte, half, word) of the instruction that is in MEM right now,
not of the one being fetched.

The red boxes are not built yet. They are the next steps, see the roadmap below.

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

Branches are decided from the ALU's zero flag: the ALU subtracts for beq and
bne, and does `slt` or `sltu` for the other four. The jalr target is
`ALUResultE & ~1`.

### What it can't do (yet)

* No ECALL, EBREAK or CSR instructions, so no traps or interrupts. FENCE runs as a no-op.
* No branch prediction. Every taken branch and every jump costs two cycles.
* Data memory is only 256 bytes and addresses wrap around (only `addr[7:2]` is
  decoded). Instruction memory is 2 KB.
* Misaligned loads and stores are not caught.

## Testing

![How make test and make bench work](docs/img/test_flow.png)

`make test` runs every program in `.test/programs/` twice, once on the pipeline
and once on the frozen single-cycle CPU, and compares all 31 registers and the
whole data memory at the end. It also prints the CPI of each run, shows every
compiler warning about `code/` (wrong widths and unconnected ports are the usual
suspects) and complains loudly if the PC ever turns into `x`.

| Program | What it checks |
|---|---|
| `nohazard` | every instruction type, spaced out with nops so nothing can collide |
| `samecycle` | a register written in WB and read in ID in the same cycle |
| `forward` | dependent instructions back to back: forwarding from MEM and WB, writes to x0, the newer value winning, store data, branch and jalr operands |
| `fwdupper` | `lui` and `auipc` results used by the very next instruction |
| `loaduse` | a load followed immediately by its use, and a bubble that must not store anything |
| `branches` | branches and jumps with nothing after them: flushes, a loop, call and return, a load feeding a branch |
| `bench_*` | the five benchmark programs (sum, fib, fact, sort, bytes) |

```
make test                                    # everything
.test/compare.sh .test/programs/forward.hex  # one program
make wave                                    # rv32i_test.hex on the pipeline, opens GTKWave
make test-ref                                # the per-instruction unit tests on the single-cycle CPU
```

`.test/tb_blocks.v` has unit tests for the flip-flop and mux building blocks.

## Running on the PYNQ-Z2 board

`fpga/fpga_top.v` puts the SoC on a PYNQ-Z2: an MMCM turns the board's 125 MHz into
50 MHz, BTN0 is the reset (held while the MMCM is not locked, released on a clock edge),
the UART runs at 115200 baud on Pmod JA, and the LEDs show what is going on:
LD0 heartbeat, LD1 running, LD2 the program stored to EXIT, LD3 bit 0 of its exit code.
The C program is part of the bitstream: Vivado reads `text.hex` and `data_words.hex`
(`imem.v`/`dmem.v` `INIT_FILE`, set through `fpga_top`'s `TEXT_HEX`/`DATA_HEX`).

```
make test-fpga-top             fpga_top in simulation: clock, reset, LEDs, 115200 baud
make fpga-sim PROG=fib         the board build of fib.c in simulation, exactly as Vivado gets it
make fpga PROG=fib             the same, then Vivado: build/fpga/fib/fpga_top.bit (about 2 minutes)
make fpga-program PROG=fib     load it over the board's USB cable (boot jumper JP1 on JTAG)
python3 -m serial.tools.miniterm /dev/serial/by-id/<adapter> 115200    the console
```

Wiring (`fpga/pynq_z2.xdc`): Pmod JA pin 1 (`uart_tx`) to the adapter's RXD, JA pin 2
(`uart_rx`) to its TXD, JA pin 5 (GND) to its GND. Do not connect the adapter's power pin.
Press BTN0 to run the program again. Global variables are not reset by BTN0: `.data` is
loaded only when the FPGA is configured.

Any USB-serial adapter works: a 3.3 V CP2102, or an Arduino Nano with its RST pin tied to
GND (then the FPGA's `uart_tx` goes to the Nano's pin labelled TX1, which feeds its USB chip).
A 5 V adapter such as the Nano must NOT drive `uart_rx` directly: use a resistor divider
(e.g. 1 kOhm in series, 2 kOhm to GND) or a level shifter on that line.

First run on the board (2026-11-06): fib printed `0 1 1 2 ... 377` through an Arduino Nano.
Pressing BTN0 restarts it; the button bounces, so a run can be cut off mid-character.

With fib: the simulation of the board build finishes after 3.76 ms (42 characters at
115200 baud); Vivado meets timing at 50 MHz with 1.7 ns slack (the longest path is the
forwarding mux into the multiplier); the design uses 3,906 LUTs (2,092 of them as memory)
and 1,005 flip-flops of the Zynq-7020.

### With the bootloader: one bitstream, programs over the UART

`boot/boot.c` is a bootloader: it sits in imem at 0x000..0x1FF (put there by the bitstream),
receives a program over `uart_rx`, stores its code at 0x200 (imem's write port) and its
data at 0x0001_0000, answers `K` and jumps to it (`E` if the checksum is wrong).

```
make boot-sim PROG=fib         simulation: the bootloader in fpga_top, fib sent at 115200 baud
make fpga-boot                 the bitstream with the bootloader (once, about 2 minutes)
make fpga-program PROG=boot    flash it
make load PROG=fib             build fib for 0x200 (BOOT=1, sw/link_boot.ld) and send it with
                               sw/load.py; then the terminal stays open (Ctrl-] to quit)
```
To load the next program, press BTN0 (back to the bootloader), then `make load PROG=...`.
Loadable programs have 384 words of imem (0x200..0x7FF). The packet format is in
`boot/packet.py`; `make test-boot` checks the bootloader on its own.

## Running C programs

The CPU runs C. Nothing in the core had to change for that: C needs bigger
memories, a memory map, a little start-up code and a way to print, and all of
that lives around the core.

It started out in a testbench (`.test/tb_c.v`), which had its own memories and
decoded the addresses itself. Now there is also `code/soc.v`: the core with
`imem.v`, a 16 KB `dmem.v` and `addr_decoder.v`, which sends RAM addresses to
dmem, `0x1000_1xxx` to the UART (`uart.v`, with `uart_tx.v` and `uart_rx.v`) and
the rest of `0x1xxx_xxxx` out of an I/O port. `put_char` in the runtime writes the
UART, so the console is the real `uart_tx` pin: `.test/tb_soc.v` loads the program,
decodes that pin like a PC terminal, and plays the exit and cycle registers on the
I/O port. The same binary prints through a USB-serial adapter on the FPGA board.

```
make c                         # build every program in sw/examples both ways, run it everywhere
.test/run_c.sh sum10           # just one
```

```
=== sum10  (console of the SoC, rv32im build)
sum of 1..10 = 55
```

The pipeline has the M extension (`mul`, `div`, `rem` and the rest), so every
program is built twice: with `-march=rv32i`, where `*`, `/` and `%` are calls
into libgcc, and with `-march=rv32im`. The rv32i build runs on the single-cycle
CPU, which is the golden reference and has no M, and on the pipeline. The rv32im
build runs on the pipeline and on the SoC. All four runs must print the same
text and return the same exit code. Console lines marked `[cycles]` are
measurements read from the `CYCLES` register, so they are shown but not compared.

| Program | Shows | Instructions (rv32i) | Cycles, rv32i | Cycles, rv32im | Speedup |
|---|---|---|---|---|---|
| `sum10_exit` | the smallest program: the answer comes back as the exit code | 62 | 91 | 91 | 1.0× |
| `sum10` | the same, printed on the console | 386 | 556 | 486 | 1.1× |
| `strings` | text in `.rodata` and `.data`, byte loads and stores | 1,269 | 1,843 | 1,829 | 1.0× |
| `sort` | arrays and pointers | 4,297 | 6,030 | 5,094 | 1.2× |
| `fib` | the first 15 Fibonacci numbers; the 15th (377) is the exit code | 2,537 | 3,477 | 2,715 | 1.3× |
| `factorial` | recursion and the stack, and multiplication | 8,075 | 11,720 | 5,868 | 2.0× |
| `primes` | `%` in the inner loop | 18,761 | 26,978 | 12,646 | 2.1× |
| `opcost` | what one `*`, `/` and `%` costs, measured with `CYCLES` | 30,286 | 45,067 | 12,070 | 3.7× |
| `matmul` | an 8 × 8 matrix multiply: 512 multiply-adds | 66,651 | 93,436 | 27,289 | 3.4× |

Where the speedup comes from, measured by `opcost` on the pipeline:

| One operation | rv32i (libgcc) | rv32im |
|---|---|---|
| `a * b` | about 64 extra cycles (`__mulsi3`) | none, `mul` takes one cycle like `add` |
| `a / b`, `a % b` | about 215 extra cycles (`__divsi3`, `__modsi3`) | 32 extra cycles: the divider works one bit per cycle and the pipeline waits |

`matmul` shows it best: its 512 multiply-adds take 55,467 cycles with libgcc and
5,120 with `mul`, almost eleven times fewer. The divider is iterative on purpose:
a divide in one cycle made the whole CPU run at 9.9 MHz on the Artix-7, the
iterative one keeps it at 66.9 MHz with the 16 KB data memory (73.4 MHz in the
benchmark, which uses 64 words, see "Benchmark results").

The memory map, the start-up code and how to write your own program are in
[`sw/README.md`](sw/README.md). There is also a narrated six-part video course
about all of this in [`courses/2-running-c/`](courses/2-running-c).

## Benchmark results

The benchmark programs run on the single-cycle CPU to count instructions and
their mix (those depend only on the program), and on the pipeline to count
clock cycles. A run only counts if the pipeline ends with exactly the same
registers and memory. After that, synthesis measures Fmax, area and power on
three targets. The details are in [`bench/README.md`](bench/README.md). The
section below is rewritten by `make bench` every time, so it always matches the
current design.

<!-- BENCH:START - generated by bench/scripts/report.py, edits here are overwritten -->
Generated 2026-11-04 19:13 by `make bench` (clock constraint 10 ns, `SYN_IMEM=ram`). Full report: [`logs/benchmark_report.txt`](logs/benchmark_report.txt).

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

Same programs, tools and settings. The single-cycle results are frozen in [`logs/single_cycle/benchmark_report.json`](logs/single_cycle/benchmark_report.json) (measured 2026-10-28 04:22).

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

## Roadmap

![Roadmap](docs/img/roadmap.png)

The pipeline is done and verified. These are the next steps, in order. Each one
gets tests in the same style as the pipeline, and `make bench` keeps track of
what it costs.

**1. C programs on the CPU.** *Running in simulation, see "Running C programs"
above. The memory map still lives in the testbench, step 2 moves it into hardware.*
Choose a memory map (code at `0x0000_0000`, data and stack at `0x0001_0000`,
I/O at `0x1000_0000`). Make both memories bigger and decode addresses by range.
Write a linker script and a small `crt0.S` that sets the stack pointer, clears
`.bss` and calls `main`. Load the program's constant data (`.rodata`, `.data`)
into data memory as a second hex file, because loads cannot read instruction
memory. Add two memory-mapped registers to the testbench, a console that prints
characters and an exit register that ends the simulation. Then compile with
`riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32`, link `libgcc` for multiply
and divide, and run C tests on both CPUs.

**1b. The M extension.** *Done.* `mul`, `mulh`, `mulhsu` and `mulhu` in one
cycle (`code/muldiv.v`, one signed 33 × 33 multiply on DSP blocks), `div`,
`divu`, `rem` and `remu` in 33 cycles (`code/divider.v`, a restoring divider)
while the hazard unit holds the pipeline (`StallE`, `FlushM`). Tests:
`make test-muldiv`, `make test-divider`, `make test-m` (a self-checking program in
the pipeline) and the rv32im column of `make c`. Fmax on the Artix-7: 73.4 MHz
in the benchmark (66.9 MHz with the 16 KB data memory), limited by the multiplier.

**2. A small SoC.**
Replace the direct memory hookup with a bus and address decoder (done:
`code/soc.v` and `code/addr_decoder.v`, and the C programs run on it), then add a
UART (transmit first, then receive), a timer and GPIO for the LEDs and switches.
Bring it up on an FPGA board and print "hello" to a terminal on the PC.

**3. Traps and interrupts.**
Add the CSR instructions (Zicsr) and the machine-mode registers `mstatus`,
`mie`, `mip`, `mtvec`, `mepc` and `mcause`, plus `ecall`, `ebreak`, `mret` and
illegal-instruction traps. Then timer and UART interrupts. The pipeline has to
keep traps precise: everything older than the trapping instruction finishes,
everything younger is flushed, and `mepc` points at the right instruction.

**4. Booting.**
Put a small boot ROM at the reset vector. It waits for a program on the UART,
copies it into RAM and jumps to it. For that, code has to be fetchable from RAM,
so instructions and data move into one memory with two ports. A short Python
script on the PC sends the program.

**5. Branch prediction.**
A branch target buffer and 2-bit counters in fetch, plus a small return-address
stack for `jalr`. Wrong guesses still cost two cycles, but right ones are free.
Measure the gain with `make bench` and with the C programs from step 1.

## Repository layout

```
code/*.v               the pipelined CPU (riscv.v is the core top), and soc.v around it
ref/single_cycle/      the frozen single-cycle CPU, used as the reference. Leave it alone.
.test/compare.sh       the main test: pipeline vs single-cycle on every program
.test/tb_compare.v     testbench behind compare.sh and the benchmarks
.test/programs/        test programs, assembly source and hex
.test/tb.v             the original single-cycle testbench (unit tests, +run_hex, +bench)
.test/tb_blocks.v      unit tests for the flip-flop and mux building blocks
.test/tb_c.v           testbench for C programs: 16 KB ROM and RAM, console / exit / cycle registers
.test/tb_soc.v         testbench for C programs on code/soc.v: loads the program, plays the I/O
.test/tb_decoder.v     unit test for the address decoder (make test-decoder)
.test/run_c.sh         builds the C programs for rv32i and rv32im, runs them on both CPUs and the SoC
.test/tb_muldiv.v      unit test for the multiplier (make test-muldiv)
.test/tb_divider.v     unit test for the iterative divider (make test-divider)
.test/m/mtest.S        self-checking M-extension program for the pipeline (make test-m)
sw/                    C runtime (crt0.S, link.ld, runtime.c), build script and examples
sw/load.py             sends a program to the bootloader over the UART (make load PROG=...)
boot/                  the bootloader: boot.c, boot_start.S, boot.ld, packet.py (format + test program)
fpga/                  fpga_top.v (PYNQ-Z2), pynq_z2.xdc, build.tcl, program.tcl
courses/               the video courses, one folder each (Manim sources, scripts, subtitles)
.github/workflows/     the automatic tests on GitHub
rv32i_test.hex         demo program loaded by imem.v. It stays at the top level because
                       imem.v reads it from the directory the simulator runs in.
Makefile               simulation, benchmark and synthesis targets
bench/                 benchmark programs, synthesis wrapper, tool scripts, report.py, pipe_stats.py
logs/                  benchmark_report.txt and history.csv. logs/single_cycle/ keeps the
                       single-cycle results for the comparison. Other logs are not tracked.
docs/img/              the figures in this README
docs/figures/          their Manim source. Run docs/figures/render.sh to redraw them.
```

## Requirements

* Simulation: [Icarus Verilog](https://steveicarus.github.io/iverilog/) 12 or
  newer (`-g2012`). GTKWave or ModelSim are optional.
* Benchmarks: the `riscv64-unknown-elf` binutils and Python 3.
* Synthesis, each one optional (pick with `BENCH_TARGETS`): Vivado, Quartus
  Prime Lite, and Yosys with the sky130 PDK (`SKY130_LIB`).
* Redrawing the figures: [Manim Community](https://www.manim.community/) and Pillow.
