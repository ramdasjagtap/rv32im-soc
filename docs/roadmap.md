# Roadmap

![What is built, and what comes next](img/ds_roadmap.svg)

**Where it stands (28 December 2026).** The CPU has grown into a microcontroller, and every block
has run on the board, the SPI so far only with a loop-back wire. See the
[datasheet](DATASHEET.md), its [comparison with an ATmega328P and an STM32](DATASHEET.md#12-compared-with-an-atmega328p-and-an-stm32),
and the [changelog](../CHANGELOG.md).

## Next steps

| | Step | Done when |
|---|---|---|
| 1 | **SPI on the board** with a real W25Q64 flash. With a loop-back wire it works since 28 December 2026 | `flash` and `flash_rw` work on the board |
| 2 | **The final program**: sensor, knob, PWM, DMA and buttons at the same time | it runs for an hour, and prints how much of the CPU is free |
| 3 | **Boot from SPI flash**: the bootloader copies the program from the flash | the program starts after power-on without a PC (the bitstream comes from an SD card) |
| 4 | **RISC-V architecture tests**. The smaller official set, riscv-tests, passes since 28 December 2026: 67 of 67 | the architecture tests pass for RV32IM |
| 5 | **Branch prediction**, step 5 of the plan below | fewer than 1.53 clocks per instruction in `make bench` |

Ideas from the comparison, each a small project: a watchdog, a FIFO for the UART, 400 kHz for the I2C,
`wfi` that really waits.

## What turned out differently

Two things turned out differently from the plan below. Code and data stayed in two separate
memories (step 4): the bootloader writes the program memory through a store port. And the
bootloader is part of the bitstream, not a separate ROM.

## The original plan

This is the plan from November 2026, kept as it was. Steps 1 to 4 are done.

**1. C programs on the CPU.** *Done, tag `v2-soc`.*
Choose a memory map (code at `0x0000_0000`, data and stack at `0x0001_0000`,
I/O at `0x1000_0000`). Make both memories bigger and decode addresses by range.
Write a linker script and a small `crt0.S` that sets the stack pointer, clears
`.bss` and calls `main`. Load the program's constant data (`.rodata`, `.data`)
into data memory as a second hex file, because loads cannot read instruction
memory. Add two memory-mapped registers to the testbench, a console that prints
characters and an exit register that ends the simulation. Then compile with
`riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32`, link `libgcc` for multiply
and divide, and run C tests on both CPUs.

**1b. The M extension.** *Done, tag `v3-rv32im`.* `mul`, `mulh`, `mulhsu` and `mulhu` in one
cycle (`code/muldiv.v`, one signed 33 × 33 multiply on DSP blocks), `div`,
`divu`, `rem` and `remu` in 33 cycles (`code/divider.v`, a restoring divider)
while the hazard unit holds the pipeline (`StallE`, `FlushM`). Tests:
`make test-muldiv`, `make test-divider`, `make test-m` (a self-checking program in
the pipeline) and the rv32im column of `make c`. Fmax on the Artix-7: 73.4 MHz
in the benchmark (66.9 MHz with the 16 KB data memory), limited by the multiplier.

**2. A small SoC.** *Done, tags `v2-soc`, `v4-uart`, `v5-fpga`, `v8-gpio`.*
Replace the direct memory hookup with a bus and address decoder (done:
`code/soc.v` and `code/addr_decoder.v`, and the C programs run on it), then add a
UART (transmit first, then receive), a timer and GPIO for the LEDs and switches.
Bring it up on an FPGA board and print "hello" to a terminal on the PC.

**3. Traps and interrupts.** *Done, tag `v7-interrupts`.*
Add the CSR instructions (Zicsr) and the machine-mode registers `mstatus`,
`mie`, `mip`, `mtvec`, `mepc` and `mcause`, plus `ecall`, `ebreak`, `mret` and
illegal-instruction traps. Then timer and UART interrupts. The pipeline has to
keep traps precise: everything older than the trapping instruction finishes,
everything younger is flushed, and `mepc` points at the right instruction.

**4. Booting.** *Done, tag `v6-bootloader`.*
Put a small boot ROM at the reset vector. It waits for a program on the UART,
copies it into RAM and jumps to it. For that, code has to be fetchable from RAM,
so instructions and data move into one memory with two ports. A short Python
script on the PC sends the program.

**5. Branch prediction.** *Open.*
A branch target buffer and 2-bit counters in fetch, plus a small return-address
stack for `jalr`. Wrong guesses still cost two cycles, but right ones are free.
Measure the gain with `make bench` and with the C programs from step 1.
