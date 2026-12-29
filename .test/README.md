# Testing

![How make test and make bench work](../docs/img/test_flow.png)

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

Every test at once, the way GitHub runs it on each push:

```
.test/ci.sh
```

The official RISC-V test programs for RV32I, M and machine mode, on the whole microcontroller
(details in [`riscv-tests/README.md`](riscv-tests/README.md)):

```
make test-riscv                              # all 67, and 4 of our own
make test-riscv ARGS=rv32ui/lw               # just one
```

All `make test-*` targets are listed at the top of the [`Makefile`](../Makefile).

## Files

```
.test/compare.sh       the main test: pipeline vs single-cycle on every program
.test/tb_compare.v     testbench behind compare.sh and the benchmarks
.test/programs/        test programs, assembly source and hex
.test/tb.v             the original single-cycle testbench (unit tests, +run_hex, +bench)
.test/tb_blocks.v      unit tests for the flip-flop and mux building blocks
.test/tb_c.v           testbench for C programs: 64 KB ROM and RAM, console / exit / cycle registers
.test/tb_soc.v         testbench for C programs on code/soc.v: loads the program, plays the I/O
.test/tb_decoder.v     unit test for the address decoder (make test-decoder)
.test/run_c.sh         builds the C programs for rv32i and rv32im, runs them on both CPUs and the SoC
.test/tb_muldiv.v      unit test for the multiplier (make test-muldiv)
.test/tb_divider.v     unit test for the iterative divider (make test-divider)
.test/tb_timer.v       unit test for the timer, mtime/mtimecmp/irq, step 9d-1 (make test-timer)
.test/timer/timer_soc.S the timer inside the soc: loads/stores at 0x1000_2000, step 9d-2 (make test-soc-timer)
.test/timer/irq.S      the timer interrupt in the soc: masking, mcause/mepc, sweeps, stress, step 9d-3 (make test-irq)
.test/uart/irq_uart.S  the UART receive interrupt in the soc: MEIE/MEIP, echo, priority over the timer, step 9e (make test-irq-uart)
.test/m/mtest.S        self-checking M-extension program for the pipeline (make test-m)
.test/riscv-tests/     the official riscv-tests, 67 programs, and 4 of our own on the soc (make test-riscv)
.test/csr/csrtest.S    self-checking Zicsr + counters program for the pipeline, step 9a (make test-csr)
.test/trap/traptest.S  self-checking trap program: ecall/ebreak/mret/illegal, step 9b (make test-trap)
.test/trap/precise.S   self-checking precise-trap program: traps next to branches, stalls, divides, step 9c (make test-precise)
```

The devices follow one pattern. First the block alone, then the block inside the
microcontroller, then a C program on the whole board in simulation:

| Device | Alone | In the soc | C programs on `fpga_top` |
|---|---|---|---|
| UART | `test-uart-tx`, `test-uart-rx`, `test-uart` | `test-soc-uart`, `test-irq-uart` | `test-demo`, `test-boot` |
| timer | `test-timer` | `test-soc-timer`, `test-irq` | `test-demo` |
| GPIO | `test-gpio` | `test-soc-gpio`, `test-irq-gpio` | `test-rgb`, `test-buttons` |
| SPI | `test-spi`, `test-spi-irq` | `test-soc-spi`, `test-irq-bus` | `test-flash`, `test-flash-rw` |
| I2C | `test-i2c-master`, `test-i2c`, `test-i2c-irq` | `test-soc-i2c`, `test-irq-bus` | `test-mpu`, `test-imu`, `test-imu-irq` |
| interrupt controller | `test-intc` | `test-irq-intc` | `test-imu-irq` |
| PWM | `test-pwm` | `test-soc-pwm` | `test-fade`, `test-tilt` |
| ADC | `test-adc` | `test-soc-adc` | `test-fpga-adc`, `test-knob` |
| DMA | `test-dma-regs`, `test-dma-tx`, `test-dma-rx`, `test-dmem-b`, `test-memread` | `test-soc-dma` | `test-dma-print` |

`tb_board.v` is the board in simulation, and `sim_models/` holds what is around it: a W25Q64 flash, an MPU6050, and
stand-ins for the FPGA's own blocks (clock, XADC). They behave as their datasheets say, as far as the tests need it:
only the board shows whether the real parts agree. `make check-bram` asks Yosys if the memories become block RAM.
