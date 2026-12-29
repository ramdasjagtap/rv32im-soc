# A RISC-V microcontroller, from a single-cycle CPU to a chip that runs C on an FPGA

A 32-bit **RV32IM** microcontroller in Verilog: a five-stage pipelined core with precise traps
and interrupts, 64 KB of program and 64 KB of data memory in block RAM, and UART, timer, GPIO,
SPI, I2C, PWM, ADC and DMA around it. It runs C programs without an operating system at 50 MHz
on a **PYNQ-Z2** board, where a bootloader loads programs over the serial line in seconds.

![Block diagram](docs/img/ds_block_diagram.svg)

**[Datasheet and user manual](docs/DATASHEET.md)**: pins, memory map, every register, how to use each
block from C, and a [comparison with an ATmega328P and an STM32](docs/DATASHEET.md#12-compared-with-an-atmega328p-and-an-stm32).
What comes next is in the [roadmap](docs/roadmap.md).

| Block | Address | Block | Address |
|---|---|---|---|
| UART | `0x1000_1000` | interrupt controller | `0x1000_6000` |
| timer | `0x1000_2000` | PWM, 4 channels | `0x1000_7000` |
| GPIO, 32 bits | `0x1000_3000` | ADC, 6 pins + temperature | `0x1000_8000` |
| SPI master | `0x1000_4000` | DMA | `0x1000_9000` |
| I2C master | `0x1000_5000` | | |

The CPU passes the 67 official [riscv-tests](.test/riscv-tests/README.md) for RV32I, M and machine mode, and every
block passes its tests, in simulation. What has also run on the board, and what has not yet, is
in [chapter 11 of the datasheet](docs/DATASHEET.md#11-size-speed-and-test-status).

## Quick start

```
make test                      the pipeline against the single-cycle reference
make test-riscv                the official RISC-V tests for RV32IM and machine mode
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
| [`code/`](code) | the CPU, the memories and all devices (Verilog) | [how the pipeline works](code/README.md) |
| [`ref/single_cycle/`](ref/single_cycle) | the frozen single-cycle CPU, the reference | |
| [`.test/`](.test) | testbenches, test programs, `ci.sh` | [testing](.test/README.md) |
| [`sw/`](sw) | C runtime, examples, `build.sh`, `load.py` | [running C](sw/README.md) |
| [`boot/`](boot) | the bootloader | [bootloader](boot/README.md) |
| [`fpga/`](fpga) | PYNQ-Z2 top level, pins, Vivado scripts | [on the board](fpga/README.md) |
| [`bench/`](bench), [`logs/`](logs) | benchmark flow and results | [results](bench/README.md) |
| [`courses/`](courses) | the narrated video courses (sources, scripts) | [courses](courses/README.md) |
| [`docs/`](docs) | datasheet, figures, roadmap | [datasheet](docs/DATASHEET.md), [roadmap](docs/roadmap.md) |

`rv32i_test.hex` stays at the top level: `imem.v` reads it from the folder the simulator
runs in.

## Workflow

* **`main` always works.** GitHub Actions runs `.test/ci.sh` on every push
  ([`.github/workflows/tests.yml`](.github/workflows/tests.yml)).
* **Each new thing gets its own short branch**, and goes into `main` when it is done and tested:
  ```
  git switch -c flash-boot            # work, then: .test/ci.sh
  git switch main && git merge flash-boot && git push
  git branch -d flash-boot            # the commits stay in main
  ```
* **Milestones are tags**: `v1-pipeline`, `v2-soc`, `v3-rv32im`, `v4-uart`, `v5-fpga`,
  `v6-bootloader`, `v7-interrupts`, `v8-gpio`, `v9-spi`, `v10-i2c`, `v11-intc`, `v12-pwm`,
  `v13-bram`, `v14-adc`, `v15-dma`, `v16-microcontroller`, `v17-riscv-tests` (`git checkout v3-rv32im` shows the CPU as it was then; see
  [`CHANGELOG.md`](CHANGELOG.md)).
* The branches from before this layout (`pipelined-cpu`, `c-on-cpu-course`,
  `m-extension-course`, `pipelined-cpu-animations`) were removed on 2026-11-06; their last
  state is kept in the tags `archive/<name>` (`git tag -l 'archive/*'`).
* Commit messages: `feat: ...` / `fix: ...`. Rendered videos are not committed.

## Requirements

* Simulation: [Icarus Verilog](https://steveicarus.github.io/iverilog/) 12 or
  newer (`-g2012`). GTKWave or ModelSim are optional.
* Programs: `riscv64-unknown-elf-gcc` and binutils (Ubuntu: `gcc-riscv64-unknown-elf`), Python 3.
* Board: Vivado (2026.1 used here), a PYNQ-Z2, a 3.3 V USB-serial adapter, `pyserial`.
* Synthesis, each one optional (pick with `BENCH_TARGETS`): Vivado, Quartus
  Prime Lite, and Yosys with the sky130 PDK (`SKY130_LIB`).
* Redrawing the figures: [Manim Community](https://www.manim.community/) and Pillow.

## License

[Apache License 2.0](LICENSE).
