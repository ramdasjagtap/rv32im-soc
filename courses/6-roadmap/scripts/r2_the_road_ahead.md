# Lesson 2: The road ahead

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#r-lesson-2) (length 11:29), or `videos/r2_the_road_ahead.mp4` after `./render.sh`. Subtitles: `videos/r2_the_road_ahead.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Where you stand
* `01:02` Road 1: your own microcontroller
* `03:40` Road 2: two cores
* `06:26` Road 3: firmware, bootloader and an OS
* `08:36` Research directions
* `09:33` Useful applications
* `10:08` A suggested order
* `10:48` Recap

## Where you stand

**[00:06]** Look at what you have. A pipelined RV32IM core, machine-mode traps, a timer, two interrupt lines, a UART, a bootloader, and a test suite. Small commercial RISC-V microcontrollers are built around the same kind of core.

**[00:22]** What they have and you do not, is mostly around the core: more peripherals, an interrupt controller, bigger memories, a debug port. And at the far end, a second core and the hardware an operating system needs.

**[00:38]** From here, three roads lead on. Your own microcontroller. A processor with two cores. And the software stack on top: firmware, a real bootloader, an operating system.

**[00:50]** Alongside them run research questions this design can answer, and applications it is already useful for. Let us take the roads one at a time.

## Road 1: your own microcontroller

**[01:03]** Road one. A microcontroller is a core plus the things a device needs to sense and control the world. Pins it can switch and read, that is GPIO. Pulse width modulation, to drive motors and dim LEDs. SPI and I2C, the two serial buses that connect flash chips, SD cards and almost every sensor.

**[01:26]** You already know how to add each one. It is the recipe from your UART and your timer: a page in the memory map, a few registers, a select line from the decoder, and, if it needs attention, an interrupt line.

**[01:44]** With many interrupt lines, the core needs an interrupt controller: it collects them, decides which one wins, and lets the handler read which device it was. RISC-V calls the standard one the PLIC.

**[01:59]** Here is what a first GPIO block could look like, at the next free page, 0x1000_3000. Four registers. A button on an input pin with its interrupt enabled is your third interrupt source, and a good first test for an interrupt controller.

**[02:17]** Four upgrades turn it into a microcontroller you could build a product on. Move the memories into block RAM: today 2,444 lookup tables hold them, and the chip has about six hundred kilobytes of block RAM waiting. Block RAM reads take one clock, so the fetch stage has to ask one cycle earlier.

**[02:40]** Boot from an SPI flash chip, so the program survives power-off. Add a debug port, so GDB can stop your CPU on the board. And put the devices on a standard bus such as AXI4 Lite, so you can reuse other people's IP, and reach the five hundred and twelve megabytes of DDR3 memory on the PYNQ-Z2.

**[03:05]** Before anyone else trusts your microcontroller, prove it. The official RISC-V architecture tests check every instruction against the specification, and riscv-formal lets a solver hunt for any sequence of inputs that breaks it.

**[03:19]** And then, perhaps, silicon. There are open process design kits, from SkyWater and from IHP, open tools that turn Verilog into a chip layout, and shared shuttles where a small design gets a few square millimetres on a real wafer. A core of your size fits.

## Road 2: two cores

**[03:41]** Road two: two cores. The first decision is what to copy and what to share. Each core gets its own pipeline, register file and CSRs: simply instantiate riscv twice. Each one needs an identity, so software can tell them apart: the read-only CSR mhartid, at 0xF14, reads zero on one core and one on the other.

**[04:05]** Both cores fetch an instruction every cycle, so instruction memory needs two read ports. Block RAM on the FPGA has exactly two.

**[04:15]** Data memory and the devices are shared. When both cores want the bus in the same cycle, an arbiter picks one, taking turns, and the other core stalls for a cycle, just as your pipeline already stalls for the divider.

**[04:32]** Each core also needs its own timer compare register and its own software-interrupt bit, msip. Writing the other core's msip is how one core taps the other on the shoulder. RISC-V calls this block the CLINT.

**[04:49]** Two cores bring a new kind of bug. Both add one to a shared counter. Each loads five, each adds one, each stores six. Two additions, but the counter only went up by one.

**[05:04]** The cure is the A extension: atomic instructions. amoadd reads, adds and writes back in one step that the other core cannot split, because the arbiter keeps the bus for both halves. amoswap builds a lock in three instructions. And the load-reserved, store-conditional pair builds everything else.

**[05:24]** Booting changes too. After reset, both cores start at address zero, in the same crt zero. The first instruction reads mhartid. Core zero sets up memory and runs main. Core one takes its own stack and goes to sleep with wait-for-interrupt, until core zero writes a start address and taps its msip.

**[05:47]** As steps, in the style you know: mhartid and two cores, two instruction ports, the arbiter, the atomics, the per-core interrupts. And the test that proves it: each core adds one to a shared counter a thousand times. With amoadd you must get exactly two thousand. With plain loads and stores you will not.

**[06:10]** Caches come later, and with them the hardest problem in multicore design: keeping two caches coherent. Without caches, your two cores always see the same memory, which is why this is the right place to start.

## Road 3: firmware, bootloader and an OS

**[06:27]** Road three is software, but it asks for hardware too. A full system is built in layers. At the bottom, your hardware, and a bootloader in machine mode. Today, that is where everything lives: your programs run in machine mode, with full power over the machine.

**[06:47]** Above it sit the firmware, which handles the machine-specific parts, then the kernel, in supervisor mode, and the applications, in user mode, which cannot touch the hardware directly. They ask, with ecall: the same instruction your traps already handle.

**[07:04]** And the boot becomes a chain. A tiny stage zero in ROM, like your boot dot c, loads a bigger stage one from flash or an SD card. Stage one loads the firmware and the kernel, and the kernel starts the first program.

**[07:23]** Which operating system? Climb a ladder. Rung one is your own scheduler. Rung two is FreeRTOS, a small real-time kernel. Its RISC-V port runs in machine mode and needs exactly what you built in course five: Zicsr, ecall, and a timer with mtime and mtimecmp.

**[07:43]** Zephyr asks for more memory and drivers. Linux asks for much more: supervisor and user modes, a memory management unit with page tables, Sv32 on a 32-bit core, atomic instructions, tens of megabytes of memory, and firmware such as OpenSBI underneath. It has been done on FPGA soft cores, the VexRiscv core with LiteX for example, so the road is real. It is just long.

**[08:11]** Rung one is the best next step. Your timer interrupt already stops one program. Save all thirty-one registers and mepc on that task's stack, switch the stack pointer to the other task, restore its registers, and mret. That is a context switch, and two tasks now share one CPU. Every operating system is built on that trick.

## Research directions

**[08:37]** A design you know down to every wire is a research instrument. Each of these directions starts with a question you can measure on your own CPU, with the counters you built in step nine A.

**[08:52]** Branch prediction: how much of your CPI of 1.536 is taken branches? Caches: what does a miss cost once memory is DDR? Custom instructions: RISC-V reserves opcodes for you, so a dot product or a checksum can become one instruction. How much faster is the kernel?

**[09:12]** Formal verification: can a solver find a bug your tests missed? Reliability: run the two cores in lockstep, on the same program, and compare them every cycle, as safety chips in cars do. Security, and low power. Each one is a project, a thesis, or a paper.

## Useful applications

**[09:34]** And it is useful. A robot controller is a perfect fit: PWM for the motors, interrupts from wheel encoders, I2C for an inertial sensor, and a timer tick for the control loop.

**[09:48]** A sensor node that sleeps and wakes on its timer. A teaching platform where students can see every signal, from a gate to an operating system. And a small controller inside a bigger FPGA design, managing a custom accelerator next to the Zynq's ARM cores.

## A suggested order

**[10:09]** Here is one order that keeps every step small and testable. First, finish 9e: the demo on the board. Then the official architecture tests. Then your microcontroller: GPIO, PWM, and memories in block RAM.

**[10:24]** Then a scheduler and FreeRTOS, using the traps you just built. Then two cores. Then flash boot, privilege modes and an MMU, and at the end of the road, Linux.

**[10:37]** And the research threads can start at any point, because every one of them only needs the counters and the tests you already have.

## Recap

**[10:49]** You have the core of a microcontroller; it grows with the same recipe as the UART.

**[10:56]** Microcontroller: GPIO, PWM, SPI, I2C, an interrupt controller, block RAM, JTAG.

**[11:01]** Two cores: mhartid, two fetch ports, an arbiter, atomics, a CLINT.

**[11:07]** OS ladder: your scheduler, FreeRTOS, Zephyr, then Linux with an MMU.

**[11:12]** Research: prediction, caches, custom instructions, formal, lockstep.

**[11:17]** You started with one long clock cycle. You have a computer. Where it goes next is up to you. Thank you for building it.
