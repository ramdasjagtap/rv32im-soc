# Lesson 2: What is pipelining?

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-2) (length 06:25), or `videos/02_what_is_pipelining.mp4` after `./render.sh`. Subtitles: `videos/02_what_is_pipelining.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` A laundry story
* `01:36` Two words: latency and throughput
* `02:11` The five stages of an instruction
* `03:11` Five instructions in a pipeline
* `04:30` Why 200 ps and not 160 ps?
* `05:23` The catch
* `05:56` Recap

## A laundry story

**[00:05]** Forget computers for a minute. You have four loads of dirty clothes: A, B, C and D. Every load goes through three machines: the washer, the dryer, and the folding table.

**[00:19]** Each step takes 30 minutes. So one load needs one and a half hours from dirty to folded.

**[00:29]** The slow way: finish load A completely, and only then start load B. That is how our single-cycle CPU works: one instruction at a time.

**[00:43]** Four loads take twelve slots: six hours.

**[00:47]** But look: while load A is in the dryer, the washer is empty. While load A is being folded, both the washer and the dryer are empty. Two machines out of three are always doing nothing.

**[01:04]** The smart way: as soon as load A moves to the dryer, put load B into the washer. As soon as A moves to folding, B moves to the dryer and C goes into the washer.

**[01:19]** Now, in slot three, all three machines are busy at the same time, each one with a different load.

**[01:29]** All four loads are done after six slots: three hours instead of six. That is pipelining.

## Two words: latency and throughput

**[01:37]** Notice something important. Each single load still needs one and a half hours. This is called latency: the time for one job from start to finish. Pipelining did not make it shorter.

**[01:51]** What improved is throughput: how many jobs finish per hour. Once the pipeline is full, a folded load comes out every 30 minutes.

**[02:02]** Remember this sentence: pipelining does not make one instruction faster; it makes the whole program faster, because many instructions overlap.

## The five stages of an instruction

**[02:12]** A CPU instruction is just like a load of laundry: it goes through steps. In lesson one we already saw them. We call them the five stages.

**[02:24]** Fetch, or I F: read the instruction from instruction memory, compute PC + 4.

**[02:30]** Decode, or I D: control unit decodes it, read source registers, build immediate.

**[02:36]** Execute, or E X: ALU computes (add, compare, address...), branch target.

**[02:41]** Memory, or M E M: loads read / stores write the data memory.

**[02:48]** Write back, or W B: write the result into the destination register.

**[02:53]** The washer, dryer and folding table become the instruction memory, the register file, the ALU, the data memory, and the register file write. Five machines, so up to five instructions can be inside the CPU at the same time.

## Five instructions in a pipeline

**[03:11]** This drawing is called a pipeline diagram. Each row is one instruction. Each column is one clock cycle. A coloured box tells you which stage the instruction is in during that cycle.

**[03:25]** Cycle 1: the load is fetched.

**[03:29]** Cycle 2: the load moves to decode, and the add is fetched behind it.

**[03:35]** Cycle 3: three instructions are inside the CPU.

**[03:39]** Cycle 4: four.

**[03:41]** Cycle 5: all five stages are busy, each with a different instruction. The pipeline is full.

**[03:48]** From now on, one instruction finishes every single cycle.

**[03:57]** Let us compare. The single-cycle CPU needs 5 cycles of 800 picoseconds: 4000 picoseconds. The pipelined CPU needs 9 cycles, but each cycle is only 200 picoseconds: 1800 picoseconds.

**[04:10]** The first four cycles are spent filling the pipe. A real program runs millions of instructions, so the filling time does not matter. In the long run, one instruction finishes every 200 picoseconds instead of every 800. That is four times more instructions per second.

## Why 200 ps and not 160 ps?

**[04:30]** Why is the pipelined clock 200 picoseconds? The clock is one shared signal, so every stage gets the same amount of time.

**[04:40]** That time must fit the slowest stage. Fetch, execute and memory need 200, so the clock is 200. Decode and write back need only 100, so they wait half of their cycle.

**[04:54]** So the rule changes. Single-cycle: the clock fits the slowest instruction. Pipelined: the clock fits the slowest stage. With five perfectly equal stages we would get five times the speed. With our unequal stages we get four.

**[05:10]** Notice also that one instruction now takes five cycles of 200, that is 1000 picoseconds, longer than 800. Latency got a bit worse; throughput got much better.

## The catch

**[05:23]** Sounds too easy? There is a catch. Instructions in a program are not like independent laundry loads. One instruction often needs the result of the one just before it. And a branch decides where the next instruction comes from.

**[05:42]** These four problems are what the rest of this course is about. We solve them one at a time, and each solution is a small, clear piece of hardware.

## Recap

**[05:56]** Pipelining = overlap the stages of different instructions.

**[06:00]** Latency (one instruction) stays the same or gets a bit longer.

**[06:06]** Throughput (instructions per second) goes up, ideally by the number of stages.

**[06:11]** RISC-V's five stages: Fetch, Decode, Execute, Memory, Write back.

**[06:16]** Pipelined clock period = the slowest stage.

**[06:19]** In the next lesson: Cutting the datapath into stages.
