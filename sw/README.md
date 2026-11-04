# Running C on the CPU

Everything here is software. The CPU core in `code/` is not changed: the memories,
the memory map and the I/O live around it. They are in two places: in the
testbench `.test/tb_c.v`, and in `code/soc.v`, where `addr_decoder.v` sends each
address to the 16 KB `dmem.v` or out of the I/O port (`.test/tb_soc.v` plays
the console, exit and cycle registers on that port).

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
| `0x1000_0000` | `CONSOLE`: write a character to print it | |
| `0x1000_0004` | `EXIT`: write a value to stop, it becomes the exit code | |
| `0x1000_0008` | `CYCLES`: read the number of clock cycles since reset | |

Constants (`.rodata`) sit in RAM and not next to the code, because the CPU has
separate instruction and data memories and a load can only read data memory.

## The pieces

| File | What it does |
|---|---|
| `link.ld` | The linker script: the memory map above, and where each section goes. |
| `crt0.S` | Runs before `main`: sets the stack pointer, clears `.bss`, calls `main`, writes its return value to `EXIT`. |
| `runtime.h`, `runtime.c` | The whole "C library": `put_char`, `print`, `print_int`, `print_hex`, and `memset`/`memcpy` (GCC may call those by itself). |
| `build.sh` | Compiles with `riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2`, links with `libgcc` (multiply and divide in software, since RV32I has no M extension), and writes `prog.elf`, `prog.dis`, `text.hex` and `data.hex` to `build/sw/<name>/`. |
| `elf2hex.py` | Turns `prog.elf` into `text.hex` (ROM, one word per line) and `data.hex` (RAM, `.rodata` and `.data`, one byte per line). |

## The examples

| Program | Shows | Instructions (rv32i) | Cycles, rv32i | Cycles, rv32im | Speedup |
|---|---|---|---|---|---|
| `sum10_exit.c` | the smallest program: the answer comes back as the exit code | 57 | 85 | 85 | 1.0× |
| `sum10.c` | the same, printed on the console | 321 | 474 | 404 | 1.2× |
| `strings.c` | text in `.rodata` and `.data`, byte loads and stores | 958 | 1,439 | 1,425 | 1.0× |
| `sort.c` | arrays and pointers | 3,902 | 5,576 | 4,640 | 1.2× |
| `fib.c` | the first 15 Fibonacci numbers; the 15th (377) is the exit code | 2,358 | 3,285 | 2,523 | 1.3× |
| `factorial.c` | recursion and the stack, and multiplication | 7,708 | 11,298 | 5,446 | 2.1× |
| `primes.c` | `%` in the inner loop | 18,391 | 26,558 | 12,226 | 2.2× |
| `opcost.c` | what one `*`, `/` and `%` costs, measured with `CYCLES` | 29,337 | 43,841 | 10,868 | 4.0× |
| `matmul.c` | an 8 × 8 matrix multiply: 512 multiply-adds | 65,098 | 91,423 | 25,280 | 3.6× |

Cycles are on the pipelined CPU; instructions are counted on the single-cycle CPU, rv32i build.

## Writing your own

Put `mine.c` in `sw/examples/`, `#include "runtime.h"`, and run
`.test/run_c.sh mine`. There is no C library: no `printf`, no `malloc`, no
`float`. Print with `print`, `print_int`, `print_hex` and `put_char`. `*`, `/`
and `%` work: through libgcc in the rv32i build, as `mul`/`div`/`rem` in the
rv32im build. Whatever `main` returns becomes the exit code.

To time a piece of code, read `CYCLES` before and after it, as `opcost.c` and
`matmul.c` do, and put `[cycles]` in the line that prints the result, so that
`run_c.sh` does not compare it between the CPUs.
