# Lesson 1: Why do we need a pipelined CPU?

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-1) (length 06:20), or `videos/01_why_pipeline.mp4` after `./render.sh`. Subtitles: `videos/01_why_pipeline.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` The CPU you already built
* `01:26` Following one instruction: lw
* `02:51` The slowest instruction sets the clock
* `03:44` Your own benchmark says the same
* `04:23` Most of the hardware is idle
* `05:17` The big idea
* `05:48` Recap

## The CPU you already built

**[00:05]** This is the CPU you built: a single-cycle RISC-V processor. Single-cycle means that every instruction starts and finishes inside one tick of the clock.

**[00:16]** Before we change anything, let us name the parts, because we will talk about them all the time.

**[00:24]** The PC, the program counter, holds the address of the instruction we are running.

**[00:31]** The instruction memory gives us the 32-bit instruction stored at that address.

**[00:37]** This adder computes PC plus 4, the address of the next instruction.

**[00:43]** The control unit looks at the opcode and decides what every other part must do.

**[00:50]** The register file holds the 32 registers, x0 to x31. It reads the two source registers.

**[00:58]** The extend unit builds the 32-bit immediate from the bits inside the instruction.

**[01:04]** The ALU does the math: add, subtract, compare, shift.

**[01:09]** This second adder computes the branch target: PC plus the immediate.

**[01:15]** The data memory is used only by loads and stores.

**[01:20]** And this multiplexer picks which value is written back into the register file.

## Following one instruction: lw

**[01:27]** Let us follow one instruction: load word, l w x5, 8 of x6. It reads x6, adds 8, reads data memory at that address and puts the value into x5. It is the longest trip any instruction makes.

**[01:43]** We will use simple textbook numbers for how long each part takes, measured in picoseconds. One picosecond is a millionth of a millionth of a second.

**[01:55]** Step one, fetch: the PC goes into the instruction memory and the instruction comes out. 200 picoseconds.

**[02:03]** Step two, decode: the control unit decodes it and the register file reads x6. 100 picoseconds.

**[02:11]** Step three, execute: the ALU adds x6 plus 8 to make the memory address. 200 picoseconds.

**[02:19]** Step four, memory: the data memory reads the word at that address. 200 picoseconds.

**[02:26]** Step five, write back: the value travels back and is written into x5. 100 picoseconds.

**[02:34]** Add it up: 800 picoseconds. So the clock period must be at least 800 picoseconds. If the clock ticked any faster, the load would not have finished when the next tick arrives, and x5 would get garbage.

## The slowest instruction sets the clock

**[02:54]** Different instructions need different parts of the CPU. A load uses all five steps.

**[03:00]** A store does not write a register: 700 picoseconds. An add does not touch data memory: 600. A branch only compares two registers: 500.

**[03:11]** But a clock has only one speed. It must be slow enough for the slowest instruction, the load. So every instruction gets 800 picoseconds.

**[03:21]** The store, the add and the branch finish early and then simply wait for the clock. That waiting time is wasted.

**[03:31]** This is the first problem of a single-cycle CPU: the clock is set by the single worst path in the whole design, even if that path is rarely used.

## Your own benchmark says the same

**[03:45]** Now look at the real numbers your own benchmark measured. On the Cyclone 4 FPGA, your CPU needs a clock period of 26.4 nanoseconds, so the maximum clock frequency is only 37.9 megahertz.

**[04:00]** And this is the critical path Quartus reported: instruction memory, register file, SrcB mux, ALU, data memory, result mux, and back into the register file.

**[04:11]** That is exactly the load path we just traced by hand. Your CPU runs every add and every branch at the speed of a load.

## Most of the hardware is idle

**[04:25]** There is a second, hidden problem. Watch which parts are busy while the load runs. A part lights up only while it is actually working.

**[04:45]** See it? While the data memory works, the instruction memory, the register file and the ALU do nothing. Each part is busy only for a small slice of the 800 picoseconds, and idle for the rest.

**[05:01]** It is like a restaurant with one cook who takes your order, cooks the food, serves it and washes the plate, and only then takes the next order. The stove stands cold while the plate is being washed.

## The big idea

**[05:18]** So here is the big idea. What if every part worked on a different instruction at the same time? While the data memory handles one instruction, the ALU could already work on the next one, and the instruction memory could fetch the one after that.

**[05:37]** That idea is called pipelining. It does not make one instruction faster, but it lets many more instructions finish every second.

## Recap

**[05:48]** Single-cycle: every instruction finishes in one clock cycle (CPI = 1).

**[05:53]** The clock period must fit the slowest instruction, the load: 800 ps.

**[05:59]** Faster instructions (add, branch) just wait. That time is wasted.

**[06:04]** Each hardware part is busy only for a small part of the cycle.

**[06:10]** Pipelining keeps every part busy, each on a different instruction.

**[06:15]** In the next lesson: What is pipelining?.
