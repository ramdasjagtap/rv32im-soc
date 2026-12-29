# Running C on the CPU

Everything here is software. The CPU core in `code/` is not changed: the memories,
the memory map and the I/O live around it. They are in two places: in the
testbench `.test/tb_c.v`, and in `code/soc.v`, where `addr_decoder.v` sends each
address to the 64 KB `dmem.v`, to one of the devices or out of the I/O port
(`.test/tb_soc.v` plays the exit and cycle registers on that port).

`put_char` writes the **UART**: it waits until `STATUS.tx_busy` is 0, then
stores the byte to `TXDATA`. On the SoC, `.test/tb_soc.v` decodes the `uart_tx`
pin like a PC terminal, so the console you see in simulation is exactly what the
FPGA board will send through the USB-serial adapter. `tb_c.v` (no `soc.v`) has an
ideal UART instead: never busy, prints at once.

```
make c                              # build and run every program in sw/examples
.test/run_c.sh sum10                # just one
sw/build.sh sw/examples/sum10.c     # only build it: build/sw/sum10/
MARCH=rv32im sw/build.sh            # build with the M extension: build/sw-rv32im/
```

`run_c.sh` builds each program twice, for rv32i and for rv32im. The rv32i build
runs on the frozen single-cycle CPU (the reference, which has no M) and on the
pipelined CPU; the rv32im build runs on the pipelined CPU and on the SoC. It
prints the SoC's console output and checks that all four runs printed the same
text and returned the same exit code. Lines containing `[cycles]` are
measurements, so they are shown but not compared.

## How the programs are run and checked

The CPU runs C. Nothing in the core had to change for that: C needs bigger
memories, a memory map, a little start-up code and a way to print, and all of
that lives around the core.

It started out in a testbench (`.test/tb_c.v`), which had its own memories and
decoded the addresses itself. Now there is also `code/soc.v`: the core with
`imem.v`, a 64 KB `dmem.v` and `addr_decoder.v`, which sends RAM addresses to
dmem, `0x1000_1xxx` to the UART (`uart.v`, with `uart_tx.v` and `uart_rx.v`), each other
device its own 4 KB page, and `0x1000_0xxx` out of an I/O port. `put_char` in the runtime writes the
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


Where the speedup comes from, measured by `opcost` on the pipeline:

| One operation | rv32i (libgcc) | rv32im |
|---|---|---|
| `a * b` | about 64 extra cycles (`__mulsi3`) | none, `mul` takes one cycle like `add` |
| `a / b`, `a % b` | about 215 extra cycles (`__divsi3`, `__modsi3`) | 32 extra cycles: the divider works one bit per cycle and the pipeline waits |

`matmul` shows it best: its 512 multiply-adds take 55,467 cycles with libgcc and
5,120 with `mul`, almost eleven times fewer. The divider is iterative on purpose:
a divide in one cycle made the whole CPU run at 9.9 MHz on the Artix-7, the
iterative one keeps it at 66.9 MHz with the 16 KB data memory (73.4 MHz in the
benchmark, which uses 64 words, see [`bench/README.md`](../bench/README.md)).


## Memory map

![The memory map](../docs/img/ds_memory_map.svg)

| Address | What | Size |
|---|---|---|
| `0x0000_0000` | ROM, instruction memory: `.text` | 64 KB |
| `0x0001_0000` | RAM, data memory: `.rodata`, `.data`, `.bss`, then free space, and the stack at the top (it grows down from `0x0002_0000`) | 64 KB |
| `0x1000_0000` | `CONSOLE`: write a character to print it (testbench only, the runtime no longer uses it) | |
| `0x1000_0004` | `EXIT`: write a value to stop, it becomes the exit code (testbench only) | |
| `0x1000_0008` | `CYCLES`: read the number of clock cycles since reset (testbench only; reads 0 on the board) | |
| `0x1000_000C` | `LEDS`: bit 0 drives LD3 on the board (a register in `fpga/fpga_top.v`) | |
| `0x1000_1000` to `0x1000_9FFF` | the devices: UART, timer, GPIO, SPI, I2C, interrupt controller, PWM, ADC, DMA | 4 KB each |

Every register of every device, with an example in C, is in the
[datasheet](../docs/DATASHEET.md#7-peripherals).

Constants (`.rodata`) sit in RAM and not next to the code, because the CPU has
separate instruction and data memories and a load can only read data memory.

## The pieces

| File | What it does |
|---|---|
| `link.ld` | The linker script: the memory map above, and where each section goes. |
| `crt0.S` | Runs before `main`: sets the stack pointer, clears `.bss`, calls `main`, waits until the UART has sent the last character, writes `main`'s return value to `EXIT`. |
| `csr.h` | CSRs, the timer and interrupts from C (step 9d): `read_csr`/`write_csr`/`set_csr`/`clear_csr`, the `mstatus`/`mie`/`mcause` bits, `MTIME`/`MTIMECMP`/`LEDS`, `read_mtime()` and `set_mtimecmp()` (the safe order for the two halves). A handler is a function marked `__attribute__((interrupt("machine")))`; put its address in `mtvec`. `make c` skips programs that include `csr.h` (the single-cycle reference has no traps): run them with `make fpga-sim PROG=<name>` and on the board. To type keys in the simulation (the UART receive interrupt, step 9e): `make fpga-sim PROG=<name> ARGS="+keys=hello +ms=10"`, one key per millisecond. |
| `gpio.h`, `spi.h`, `i2c.h`, `intc.h`, `pwm.h`, `adc.h`, `dma.h` | The registers of the devices and the names of their bits, with small helpers such as `spi_xfer` and `i2c_cmd`. |
| `load.py`, `link_boot.ld` | For programs that the bootloader loads: the PC side, and the memory map from 0x200 on (see [`../boot/README.md`](../boot/README.md)). |
| `runtime.h`, `runtime.c` | The whole "C library": `put_char` and `get_char` (the UART, by polling `STATUS`), `print`, `print_int`, `print_hex`, and `memset`/`memcpy` (GCC may call those by itself). |
| `build.sh` | Compiles with `riscv64-unknown-elf-gcc -march=rv32i_zicsr -mabi=ilp32 -O2` (`_zicsr` is always added, for `csr.h`), links with `libgcc` (multiply and divide in software, since RV32I has no M extension), and writes `prog.elf`, `prog.dis`, `text.hex` and `data.hex` to `build/sw/<name>/`. |
| `elf2hex.py` | Turns `prog.elf` into `text.hex` (ROM, one word per line), `data.hex` (RAM, `.rodata` and `.data`, one byte per line, for the testbenches) and `data_words.hex.0` to `.3` (the same data, one file for each byte lane of `dmem.v`, for the bitstream). |

## The examples

| Program | Shows | Instructions (rv32i) | Cycles, rv32i | Cycles, rv32im | Speedup |
|---|---|---|---|---|---|
| `sum10_exit.c` | the smallest program: the answer comes back as the exit code | 62 | 91 | 91 | 1.0× |
| `sum10.c` | the same, printed on the console | 386 | 556 | 486 | 1.1× |
| `strings.c` | text in `.rodata` and `.data`, byte loads and stores | 1,269 | 1,843 | 1,829 | 1.0× |
| `sort.c` | arrays and pointers | 4,297 | 6,030 | 5,094 | 1.2× |
| `fib.c` | the first 15 Fibonacci numbers; the 15th (377) is the exit code | 2,537 | 3,477 | 2,715 | 1.3× |
| `factorial.c` | recursion and the stack, and multiplication | 8,075 | 11,720 | 5,868 | 2.0× |
| `primes.c` | `%` in the inner loop | 18,761 | 26,978 | 12,646 | 2.1× |
| `opcost.c` | what one `*`, `/` and `%` costs, measured with `CYCLES` | 30,286 | 45,067 | 12,070 | 3.7× |
| `matmul.c` | an 8 × 8 matrix multiply: 512 multiply-adds | 66,651 | 93,436 | 27,289 | 3.4× |

Cycles are on the pipelined CPU (with `tb_c.v`'s ideal UART); instructions are counted on the
single-cycle CPU, rv32i build. On the SoC every character takes 160 cycles on the `uart_tx`
pin in simulation (`CLKS_PER_BIT` = 16), and 4,340 cycles on the board (434 at 50 MHz).

The programs that use the devices run with `make fpga-sim PROG=<name>` and on the board. Each has a test
(`make test-<name>`, with `-` for `_`), except `blink`, `echo`, `echo_irq`,
`adc_all`, `dma_rx` and `spi_loop`:

| Program | Shows | Needs on the board |
|---|---|---|
| `blink.c` | the timer interrupt blinks LD3 | |
| `echo.c`, `echo_irq.c` | the UART sends back what you type, by polling and by interrupt | |
| `demo.c` | echo, blink and primes at once | |
| `rgb.c`, `buttons.c` | GPIO: switches and LEDs; button interrupts with the debouncer | |
| `fade.c` | PWM: LD4 fades | |
| `flash.c`, `flash_rw.c` | SPI: ID, erase, program and read | W25Q64 flash |
| `mpu.c`, `imu.c`, `imu_irq.c` | I2C: find the sensor, read it, read it by interrupts | MPU6050 |
| `tilt.c` | I2C, interrupts and PWM together: tilt dims LD4 | MPU6050 |
| `knob.c` | ADC: a knob dims LD4; the chip temperature | potentiometer at A0 |
| `dma_print.c` | DMA prints a line while the CPU counts | |
| `adc_all.c` | ADC: all six pins in mV, twice a second | 3.3 V on one pin at a time |
| `dma_rx.c` | DMA from a device to memory: 8 timer values, 2 clocks apart | |
| `spi_loop.c` | the SPI receives its own bytes, alone and with DMA. In simulation: `ARGS=+spi_loop` | a wire from JB pin 2 to pin 3 |

## Writing your own

Put `mine.c` in `sw/examples/`, `#include "runtime.h"`, and run
`.test/run_c.sh mine`. There is no C library: no `printf`, no `malloc`, no
`float`. Print with `print`, `print_int`, `print_hex` and `put_char`. `*`, `/`
and `%` work: through libgcc in the rv32i build, as `mul`/`div`/`rem` in the
rv32im build. Whatever `main` returns becomes the exit code.

To time a piece of code, read `CYCLES` before and after it, as `opcost.c` and
`matmul.c` do, and put `[cycles]` in the line that prints the result, so that
`run_c.sh` does not compare it between the CPUs.
