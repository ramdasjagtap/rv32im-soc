# Lesson 1: Where we are, and the road to C

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-1) (length 04:26), or `videos/c1_big_picture.mp4` after `./render.sh`. Subtitles: `videos/c1_big_picture.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` What you built in course 1
* `00:48` Every program so far was assembly
* `01:16` The goal of this course
* `01:42` The CPU only understands numbers
* `02:09` From C to your CPU: the journey
* `03:10` What changes in your CPU?
* `03:57` Recap

## What you built in course 1

**[00:05]** Welcome back. In the first course you turned your single-cycle RISC-V CPU into a five-stage pipeline. Fetch, decode, execute, memory and write back, with a pipeline register between every two stages.

**[00:19]** You also built a hazard unit. It forwards results that are needed right away, it stalls for one cycle after a load, and it flushes the wrong instructions behind a taken branch.

**[00:34]** And you proved that it works. Eleven test programs end with exactly the same registers and memory as the single-cycle CPU, and the benchmarks run with a CPI of 1.54.

## Every program so far was assembly

**[00:48]** But look at how those programs were written. By hand, in assembly language, one instruction per line. That is fine for testing a CPU, but nobody writes real software like this.

**[01:02]** Real programs are written in a language like C, and a compiler turns them into instructions. In this course you will run C programs on the CPU you built.

## The goal of this course

**[01:16]** Here is where we are going. This is a small C program. It adds the numbers one to ten and prints the answer.

**[01:27]** And this is your pipelined CPU running it. It really prints: sum of one to ten equals fifty-five. By the end of lesson five you will understand every single step that makes this happen.

## The CPU only understands numbers

**[01:43]** Remember what your CPU actually does. Every cycle it reads one 32-bit word from instruction memory and executes it. It has no idea what C is.

**[01:54]** These nine words are the main function of our sum program, compiled. So somebody has to turn C text into words like these. That somebody is a chain of programs called the toolchain.

## From C to your CPU: the journey

**[02:10]** It starts with your C file, plain text.

**[02:14]** The compiler, gcc, translates C into RISC-V assembly: the same kind of text you wrote by hand in course one. That is lesson two.

**[02:25]** The assembler turns each assembly line into its 32-bit instruction word.

**[02:30]** The linker puts all the pieces together: your program, a small start-up file, a few helper functions, and a linker script that says where everything lives in memory. Lessons three and four.

**[02:44]** A small script turns the linked program into two files, one for instruction memory and one for data memory.

**[02:52]** And the testbench loads them into the memories around your CPU and lets it run. Lesson five puts it all together.

**[03:02]** These four extra pieces feed the linker. We will meet each one of them in this course.

## What changes in your CPU?

**[03:11]** Here is the best news of the whole course. Your CPU core does not change at all. Not one line of its Verilog.

**[03:21]** What C needs lives around the core. Bigger memories, because C programs and their data do not fit in 512 and 64 words. A fixed map that says which address is what. And a way to print text and to stop, because there is no screen and no operating system.

**[03:43]** For now all of this lives in a testbench, so you can run C today. Later, in the SoC step of the roadmap, you will build the same things as real hardware.

## Recap

**[03:58]** Course 1: a verified 5-stage pipeline, CPI 1.54.

**[04:02]** The CPU only executes 32-bit instruction words.

**[04:05]** The toolchain turns C into those words: compiler, assembler, linker.

**[04:10]** Start-up code, a memory map, libgcc and a print library complete it.

**[04:16]** The CPU core stays exactly as it is.

**[04:20]** In the next lesson: From C to instructions: the compiler.
