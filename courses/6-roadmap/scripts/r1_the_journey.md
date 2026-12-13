# Lesson 1: The journey so far

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#r-lesson-1) (length 10:27), or `videos/r1_the_journey.mp4` after `./render.sh`. Subtitles: `videos/r1_the_journey.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Six weeks, one computer
* `01:07` Step 1: the single-cycle CPU
* `01:45` Step 2: the five-stage pipeline
* `02:37` Step 3: C on your CPU
* `03:36` Step 4: the SoC and the address decoder
* `04:25` Step 5: the M extension
* `05:11` Step 6: the UART
* `05:56` Step 7: on the PYNQ-Z2 board
* `06:36` Step 8: the bootloader
* `07:24` Step 9: traps and interrupts
* `08:41` How a C program got in, and out, at every step
* `09:19` The safety net
* `09:51` Recap

## Six weeks, one computer

**[00:06]** Six weeks ago, on the twenty-eighth of October, this repository held one thing: a single-cycle RISC-V processor, with a testbench. Today it holds a small computer that runs C programs on a real FPGA board, loads them over a serial cable, and reacts to interrupts.

**[00:25]** One hundred and thirty-one commits. About nineteen hundred and fifty lines of Verilog and C, every one of them written by you. And twenty test targets that run on every push.

**[00:39]** This video walks the road once more, step by step. For each step: what you built, why it was needed, one number that was measured, and how a C program got into the machine and how its output got out.

**[00:56]** The next video looks forward: your own microcontroller, two cores, firmware and an operating system, and where this project can lead in research.

## Step 1: the single-cycle CPU

**[01:08]** It started with the single-cycle CPU. Every instruction is fetched, decoded, executed, and written back in one long clock cycle.

**[01:17]** Simple, and correct: one instruction per cycle. But the clock must wait for the slowest instruction, the load, which passes through every block. Quartus measured 26.4 nanoseconds, so 37.9 megahertz.

**[01:30]** And it never went away. It is frozen in the folder ref slash single cycle, and to this day every program that runs on your pipeline is compared, register by register, against it.

## Step 2: the five-stage pipeline

**[01:46]** Course one cut that long path into five stages, with four pipeline registers between them. Now five instructions are in flight at once, and the clock only has to fit the slowest stage.

**[02:01]** Overlap has a price: hazards. A result that is needed before it is written back is forwarded. A load followed by its use waits one cycle in decode. And a taken branch flushes the two instructions fetched behind it.

**[02:19]** Your benchmark measured it: five programs, twenty-six thousand instructions, 1.536 cycles per instruction. A little more than one, because of the stalls and flushes, but every stage is now short. And every register and every word of memory matched the single-cycle reference.

## Step 3: C on your CPU

**[02:38]** Course two taught the machine C. The compiler turns a C file into RISC-V instructions, the linker gives every function and variable its address, and a small script turns the result into two hex files: one for instruction memory, one for data memory.

**[02:57]** Before main can run, someone must set up the stack. That is crt zero, the start-up code, in sw slash crt zero dot S. It points the stack pointer at the top of data memory, clears the global variables, calls main, and reports main's return value.

**[03:17]** At this step, the program got in through the testbench, which loads the hex files into the memories before reset. Output went out through CONSOLE, an address the testbench watches. And make c ran every program on both CPUs and compared them.

## Step 4: the SoC and the address decoder

**[03:37]** A CPU alone is not a computer. Step eight put it into a system on a chip, soc dot v: the core, an instruction memory, and a data bus.

**[03:49]** Every load and store now goes to the address decoder. It looks at the upper bits of the address and raises exactly one select line. That table, the memory map, is the contract between your hardware and every program.

**[04:06]** Notice the pattern. Each new device so far took the same three things: a page in the map, a select line from the decoder, and one more input on the read-data multiplexer. Remember it: it is how your microcontroller will grow.

## Step 5: the M extension

**[04:26]** Course three added multiply and divide, the M extension. A multiply fits in one cycle in the execute stage, because the FPGA has hard multiplier blocks, the DSP slices.

**[04:38]** Division is different. A divider that finishes in one cycle is a chain of thirty-two subtractions. Vivado measured it: the clock would fall from 81.9 to 10.5 megahertz, for an instruction most programs rarely use.

**[04:54]** So you built an iterative divider: one quotient bit per cycle, thirty-two cycles, while the pipeline waits. A slow divide, and a fast clock for everything else. That is the kind of trade-off computer architecture is made of.

## Step 6: the UART

**[05:12]** Then the machine learned to talk. Your UART sends a byte as a frame on one wire: a start bit, eight data bits, lowest bit first, and a stop bit. Here is the letter A.

**[05:27]** At a hundred and fifteen thousand two hundred baud and fifty megahertz, each bit lasts four hundred and thirty-four clock cycles. uart_tx counts them to send, and uart_rx samples in the middle of each bit to receive.

**[05:43]** Three registers at 0x1000_1000 make it a device that software can use. And put_char stopped writing to a testbench address: it now sends real frames on a real wire.

## Step 7: on the PYNQ-Z2 board

**[05:57]** Step eight D took it out of simulation. fpga top wraps your SoC for the PYNQ-Z2 board: a clock manager turns the board's 125 megahertz into fifty, and the UART pins go to a small USB serial adapter, and from there to a terminal on the PC.

**[06:18]** Vivado met timing with 1.41 nanoseconds to spare, and the whole system used about four thousand three hundred lookup tables: eight percent of the chip. And on the sixth of November, the Fibonacci program printed its numbers from real silicon.

## Step 8: the bootloader

**[06:37]** One problem remained. A new program meant a new bitstream: minutes of Vivado for every change. So you gave instruction memory a write port, and wrote a bootloader in C.

**[06:50]** It lives in the first five hundred and twelve bytes. It receives a program over the serial line, writes it into instruction memory from address 0x200, answers K, and jumps to it. The Fibonacci program is four hundred and sixty bytes: forty milliseconds on the wire, instead of minutes in Vivado.

**[07:12]** On the nineteenth of November it worked on the board. From then on, the board was a computer you could program from the command line.

## Step 9: traps and interrupts

**[07:24]** Course five answered the last big question: how does a processor deal with the unexpected? A key press, a timer, an illegal instruction, a request for help.

**[07:36]** Five steps. The CSR instructions and the counters. The trap registers and the instructions that enter and leave a trap. Then the hard part: precise traps in a pipeline with five instructions in flight. Then the timer, and the UART interrupt.

**[07:55]** This is your SoC today. Two new wires go into the core: one from the timer, one from the UART's receiver.

**[08:05]** And here is what it bought. With polling, one key cost 4132 cycles of waiting. With your interrupt, the handler takes about twenty-five cycles, and the rest of the time belongs to main. Last week your echo program counted 20,961 passes of its own loop while five keys came and went.

**[08:27]** To be exact: the timer and UART interrupts are verified in simulation, on the same fpga top that goes to the board. Running them on the board is your next step.

## How a C program got in, and out, at every step

**[08:42]** Let us put the C story in one table. At first, the testbench did everything: it loaded the program and watched for output.

**[08:52]** With the UART, output became real frames on a wire, still checked in simulation.

**[08:59]** On the board, the program was baked into the bitstream, and the output reached a real terminal. With the bootloader, the program travels over the same cable.

**[09:11]** And with interrupts, the program no longer asks the hardware whether something happened. The hardware tells it.

## The safety net

**[09:20]** One thing made all of this possible at this speed: tests. Almost every step got its test before the Verilog was written, and twenty test targets run on GitHub on every push.

**[09:34]** Self-checking programs, a frozen reference to compare against, and new tests tried first on a deliberately broken design, to prove they can fail. When you change something big, the net tells you within two minutes what you broke.

## Recap

**[09:52]** Single-cycle: CPI 1, but a 26.4 ns clock. Pipeline: CPI 1.536, short stages.

**[09:58]** C runs through gcc, the linker, crt0 and your memory map.

**[10:03]** SoC, M extension, UART: a computer with a device bus and a serial port.

**[10:10]** On the PYNQ-Z2 at 50 MHz, 4,294 LUTs, loaded by your own bootloader.

**[10:16]** Traps and interrupts: the CPU reacts to the world instead of polling it.

**[10:22]** In the next lesson: The road ahead.
