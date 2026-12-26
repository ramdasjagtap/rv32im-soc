# Roadmap

![Roadmap](img/roadmap.png)

**Where it stands (2026-12-26).** Steps 1 to 4 below are done, and the project grew into a
microcontroller: see the [datasheet](DATASHEET.md) and the [changelog](../CHANGELOG.md).

| Open | |
|---|---|
| on the board | block RAM, ADC, DMA, and the SPI with a real flash chip |
| the final program | everything at once: sensor, knob, PWM, DMA, buttons |
| boot from SPI flash | the program survives when the power goes off |
| RISC-V architecture tests | check the CPU against the official suite |
| branch prediction | step 5 below |

Two things turned out differently from the plan below. Code and data stayed in two separate
memories (step 4): the bootloader writes the program memory through a store port. And the
bootloader is part of the bitstream, not a separate ROM.

## The original plan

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
