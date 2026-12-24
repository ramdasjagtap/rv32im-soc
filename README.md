# A RISC-V CPU, from single cycle to running C on an FPGA

A five-stage pipelined **RV32IM** RISC-V core in Verilog, inside a small SoC (64 KB
instruction and 64 KB data memory in block RAM, address decoder, UART). It runs C programs without an operating system, in
simulation and on a **PYNQ-Z2** board, where a bootloader loads programs over the serial
line. Every test compares the pipeline bit for bit with the frozen single-cycle CPU it
started from.

## Quick start

```
make test                      the pipeline against the single-cycle reference
make c                         the C programs in sw/examples: reference, pipeline and SoC
.test/ci.sh                    every test, as GitHub runs it on each push
make fpga PROG=fib             bitstream with fib.c inside, for the PYNQ-Z2
make fpga-program PROG=fib     load it into the board
make fpga-boot                 bitstream with the bootloader (once) ...
make load PROG=fib             ... then send any program over the UART in seconds
make bench                     simulation + synthesis + report (bench/README.md)
```
All targets, with a one-line description each, are at the top of the [`Makefile`](Makefile).

## Where things are

| Folder | What | Details |
|---|---|---|
| [`code/`](code) | the CPU and the SoC (Verilog) | [how the pipeline works](code/README.md) |
| [`ref/single_cycle/`](ref/single_cycle) | the frozen single-cycle CPU, the reference | |
| [`.test/`](.test) | testbenches, test programs, `ci.sh` | [testing](.test/README.md) |
| [`sw/`](sw) | C runtime, examples, `build.sh`, `load.py` | [running C](sw/README.md) |
| [`boot/`](boot) | the bootloader | [bootloader](boot/README.md) |
| [`fpga/`](fpga) | PYNQ-Z2 top level, pins, Vivado scripts | [on the board](fpga/README.md) |
| [`bench/`](bench), [`logs/`](logs) | benchmark flow and results | [results](bench/README.md) |
| [`courses/`](courses) | the narrated video courses (sources, scripts) | [courses](courses/README.md) |
| [`docs/`](docs) | figures, [roadmap](docs/roadmap.md) | |

`rv32i_test.hex` stays at the top level: `imem.v` reads it from the folder the simulator
runs in.

## Workflow

* **`main` always works.** GitHub Actions runs `.test/ci.sh` on every push
  ([`.github/workflows/tests.yml`](.github/workflows/tests.yml)).
* **New work goes on a short branch**, then into `main`:
  ```
  git checkout -b feat/<topic>        # work, then: .test/ci.sh
  git checkout main && git merge feat/<topic> && git push && git branch -d feat/<topic>
  ```
* **Milestones are tags**: `v1-pipeline`, `v2-soc`, `v3-rv32im`, `v4-uart`, `v5-fpga`,
  `v6-bootloader`, `v7-interrupts`, `v8-gpio` (`git checkout v3-rv32im` shows the CPU as it was then; see
  [`CHANGELOG.md`](CHANGELOG.md)).
* **`main` is the only branch on GitHub.** The branches used before this layout
  (`pipelined-cpu`, `c-on-cpu-course`, `m-extension-course`, `pipelined-cpu-animations`)
  were removed on 2026-11-06; their last state is kept in the tags `archive/<name>`
  (`git tag -l 'archive/*'`).
* Commit messages: `feat: ...` / `fix: ...`. Rendered videos are not committed.

## Requirements

* Simulation: [Icarus Verilog](https://steveicarus.github.io/iverilog/) 12 or
  newer (`-g2012`). GTKWave or ModelSim are optional.
* Programs: `riscv64-unknown-elf-gcc` and binutils (Ubuntu: `gcc-riscv64-unknown-elf`), Python 3.
* Board: Vivado (2025.1 used here), a PYNQ-Z2, a 3.3 V USB-serial adapter, `pyserial`.
* Synthesis, each one optional (pick with `BENCH_TARGETS`): Vivado, Quartus
  Prime Lite, and Yosys with the sky130 PDK (`SKY130_LIB`).
* Redrawing the figures: [Manim Community](https://www.manim.community/) and Pillow.

## License

[Apache License 2.0](LICENSE).
