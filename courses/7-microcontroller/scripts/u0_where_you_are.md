# Lesson 0: Where you are now

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-0) (length 05:10), or `videos/u0_where_you_are.mp4` after `./render.sh`. Subtitles: `videos/u0_where_you_are.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` What is finished
* `01:08` What makes it a microcontroller
* `01:57` The missing blocks
* `02:30` One pattern for every device
* `03:23` The path of an interrupt today
* `04:04` The order of the work
* `04:36` Recap

## What is finished

**[00:06]** Welcome to the last part of the microcontroller. Before we add anything, let us write down honestly what you have.

**[00:15]** A pipelined RV32IM processor with precise traps. A UART with a bootloader. A timer, and GPIO with edge interrupts and a debouncer. All of this has run on your board.

**[00:28]** SPI and I2C are finished too, but so far only in simulation. The flash chip is still missing, and the motion sensor waits for its board test. Until then we say simulated, not proven.

**[00:44]** Your last bitstream uses about five thousand lookup tables, under ten percent of the chip. There is plenty of room.

**[00:53]** But look at the two numbers on the right. Almost half of those lookup tables are used as memory, while one hundred and forty real memory blocks sit idle. Lesson four fixes that.

## What makes it a microcontroller

**[01:08]** What is a microcontroller? A processor, memory, and input and output devices on one chip, built to run one program that reacts to the outside world. The devices matter as much as the processor.

**[01:24]** So compare with two chips you can buy. On the left, the one on an Arduino Uno. Next to it, a popular thirty-two bit chip, the STM32.

**[01:35]** And on the right, yours, when this course is finished. It stands comfortably between them.

**[01:42]** One difference remains. Those chips keep their program in flash when the power goes off. Yours keeps it in RAM, and forgets. We come back to that in the last lesson.

## The missing blocks

**[01:57]** Here is your chip as a map. In blue, what exists.

**[02:02]** SPI and I2C exist, but they cannot call the processor yet. Each gets a done interrupt.

**[02:10]** In green, five new blocks. An interrupt controller, that tells the handler who called. PWM, for lights and motors. Block RAM, for real memory.

**[02:20]** An analog to digital converter, to read a voltage. And DMA, a small machine that moves data without the processor.

## One pattern for every device

**[02:31]** The good news is that you already know how to add a device. The processor puts out an address. The decoder looks at the upper bits and selects one page.

**[02:44]** The selected device answers on R data, in the same clock cycle. Every new block hangs on this same bus.

**[02:53]** Three rules hold for all of them. A write happens at the clock edge.

**[02:59]** A read has no side effect. Read a register twice and you get the same answer. A flag is cleared only by a write.

**[03:10]** And an answer never waits. If a device is slow, it says so in a busy bit. Remember these three. Block RAM and DMA will both lean on them.

## The path of an interrupt today

**[03:24]** One more thing to refresh: how an interrupt travels. A device raises its wire. The SoC ORs the wires together into one, called I R Q external.

**[03:36]** The CSR block takes the trap only if the request, the external enable, and the global enable are all one. The hardware saves the PC, switches further interrupts off, and jumps to your handler.

**[03:51]** And then the handler has to find out which device called. With one wire for everybody, it must ask them all. That is the problem lesson two solves.

## The order of the work

**[04:05]** The order is not random. First the small change: done interrupts, in two blocks you know well.

**[04:12]** Now four devices share a wire, so the interrupt controller comes next. Then PWM, a quick one that you can see on the board.

**[04:23]** Then block RAM. It gives you space, and a second port that DMA needs. Then the converter. And DMA comes last, because it uses almost everything before it.

## Recap

**[04:37]** You have a working computer: CPU, traps, UART, timer, GPIO, SPI, I2C.

**[04:42]** A microcontroller needs the devices around the CPU as much as the CPU.

**[04:48]** Every device follows one pattern: sel, we, addr, wdata in; rdata out.

**[04:54]** Reads have no side effect, and answers never wait.

**[04:58]** Six steps are left, each one with its own test.

**[05:03]** In the next lesson: let SPI and I2C say "I am done".
