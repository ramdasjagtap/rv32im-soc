# Running C on the CPU

Everything here is software. The CPU core in `code/` is not changed: the memories,
the memory map and the I/O live around it. They are in two places: in the
testbench `.test/tb_c.v`, and in `code/soc.v`, where `addr_decoder.v` sends each
address to the 16 KB `dmem.v`, to the UART (`uart.v`) or out of the I/O port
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

## Memory map

| Address | What | Size |
|---|---|---|
| `0x0000_0000` | ROM, instruction memory: `.text` | 16 KB |
| `0x0001_0000` | RAM, data memory: `.rodata`, `.data`, `.bss`, then free space, and the stack at the top (it grows down from `0x0001_4000`) | 16 KB |
| `0x1000_0000` | `CONSOLE`: write a character to print it (testbench only, the runtime no longer uses it) | |
| `0x1000_0004` | `EXIT`: write a value to stop, it becomes the exit code (testbench only) | |
| `0x1000_0008` | `CYCLES`: read the number of clock cycles since reset (testbench only; reads 0 on the board) | |
| `0x1000_1000` | `UART_TXDATA`: write a byte to send it (ignored while `tx_busy` = 1) | |
| `0x1000_1004` | `UART_STATUS`: bit 0 `tx_busy`, bit 1 `rx_valid`; write 2 to clear `rx_valid` | |
| `0x1000_1008` | `UART_RXDATA`: the last byte received | |

Constants (`.rodata`) sit in RAM and not next to the code, because the CPU has
separate instruction and data memories and a load can only read data memory.

## The pieces

| File | What it does |
|---|---|
| `link.ld` | The linker script: the memory map above, and where each section goes. |
| `crt0.S` | Runs before `main`: sets the stack pointer, clears `.bss`, calls `main`, waits until the UART has sent the last character, writes `main`'s return value to `EXIT`. |
| `runtime.h`, `runtime.c` | The whole "C library": `put_char` and `get_char` (the UART, by polling `STATUS`), `print`, `print_int`, `print_hex`, and `memset`/`memcpy` (GCC may call those by itself). |
| `build.sh` | Compiles with `riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2`, links with `libgcc` (multiply and divide in software, since RV32I has no M extension), and writes `prog.elf`, `prog.dis`, `text.hex` and `data.hex` to `build/sw/<name>/`. |
| `elf2hex.py` | Turns `prog.elf` into `text.hex` (ROM, one word per line) and `data.hex` (RAM, `.rodata` and `.data`, one byte per line). |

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

## Writing your own

Put `mine.c` in `sw/examples/`, `#include "runtime.h"`, and run
`.test/run_c.sh mine`. There is no C library: no `printf`, no `malloc`, no
`float`. Print with `print`, `print_int`, `print_hex` and `put_char`. `*`, `/`
and `%` work: through libgcc in the rv32i build, as `mul`/`div`/`rem` in the
rv32im build. Whatever `main` returns becomes the exit code.

To time a piece of code, read `CYCLES` before and after it, as `opcost.c` and
`matmul.c` do, and put `[cycles]` in the line that prints the result, so that
`run_c.sh` does not compare it between the CPUs.
