# Lesson 6: Bigger C programs

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-6) (length 05:13), or `videos/c6_bigger_programs.mp4` after `./render.sh`. Subtitles: `videos/c6_bigger_programs.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:29` Arrays and pointers: bubble sort
* `01:08` Recursion and multiplication: factorial
* `01:50` Text: strings
* `02:33` Division: prime numbers
* `03:01` All results
* `03:29` Writing your own
* `03:51` What comes next
* `04:34` Recap

## Introduction

**[00:05]** You can now run any C program that fits the rules from this course. Let's look at four bigger ones. Each one shows a new part of C, and how it maps onto your CPU. All of them are in sw slash examples, and all of them really ran on your pipelined CPU to make this video.

## Arrays and pointers: bubble sort

`sw/examples/sort.c`, output on the pipelined CPU:

```
before: 42 7 19 3 88 -5 23 61 0 15 99 34
after:  -5 0 3 7 15 19 23 34 42 61 88 99
```

**[00:30]** First, sorting. bubble_sort gets a pointer to the array and its length. In assembly a pointer is simply an address in a register, and a of j is a load from that address plus four times j.

**[00:46]** The two nested loops compare neighbours and swap them, with loads and stores to RAM. Twelve numbers, including a negative one, come out in order.

**[00:57]** Three thousand nine hundred instructions, CPI one point four three. Sorting has plenty of branches, and every taken one costs your pipeline two cycles.

## Recursion and multiplication: factorial

`sw/examples/factorial.c`, output on the pipelined CPU:

```
1! = 1
2! = 2
3! = 6
4! = 24
5! = 120
6! = 720
7! = 5040
8! = 40320
9! = 362880
10! = 3628800
```

**[01:09]** Next, factorial. It calls itself, so this is the stack from lesson four in action: ten frames deep for ten factorial.

**[01:18]** Every n times factorial of n minus one is a call to underscore underscore mulsi3. The results grow fast: ten factorial is three million six hundred twenty-eight thousand eight hundred, still fits in a 32-bit int.

**[01:34]** One detail: the function is marked noinline. Without it, gcc is clever enough to turn the recursion into a plain loop, which is faster but hides the stack. Compilers often rewrite your code like that.

## Text: strings

`sw/examples/strings.c`, output on the pipelined CPU:

```
text:     pipelined risc-v
length:   16
upper:    PIPELINED RISC-V
reversed: V-CSIR DENILEPIP
```

**[01:50]** Third, text. A C string is just bytes in memory, ending with a zero byte.

**[01:57]** message is a global char array, so it lives in dot data, in RAM, and we are allowed to change it. to_upper subtracts thirty-two from each lower-case letter in place, using byte loads and byte stores: lbu and sb. That is the byte access you built into data memory in your very first CPU.

**[02:21]** The labels in quotes, like text and length, are constants in dot rodata. Both sections are in RAM, loaded from data dot hex before the program starts.

## Division: prime numbers

`sw/examples/primes.c`, output on the pipelined CPU:

```
primes below 100:
2 3 5 7 11 13 17 19 23 29
31 37 41 43 47 53 59 61 67 71
73 79 83 89 97 
count = 25
```

**[02:34]** Last, the primes below one hundred, by trial division. n percent d is the remainder of a division, so every test calls underscore underscore modsi3.

**[02:45]** Twenty-five primes. This program executes eighteen thousand instructions, and most of them are inside libgcc doing division one bit at a time. This is where a hardware divider, the M extension, would pay off the most.

## All results

**[03:01]** Here are all six programs, measured on your pipelined CPU, each one checked against the single-cycle CPU.

**[03:09]** Notice the CPI. Between one point four three and one point five, very close to the one point five four of the benchmarks in course one. Real C code behaves just like the benchmarks did: most lost cycles are flushes after branches, calls and returns.

## Writing your own

**[03:30]** Writing your own program is easy. Here are the rules of this little world.

**[03:36]** Then run it with run_c dot sh. If the two CPUs ever disagree, it says FAIL, and you have found either a CPU bug or a program that reads uninitialised memory.

## What comes next

**[03:51]** This completes step one of your roadmap: C runs on your CPU. But be honest about one thing: the memory map, the bigger memories and the console all live in the testbench. On an FPGA board there is no testbench.

**[04:08]** So the next step is yours to build in Verilog: the SoC. A real address decoder, real 16 kilobyte memories, and a UART instead of the console address, so your programs can print to a terminal on your laptop. Then interrupts, then a boot loader, and finally branch prediction, measured with the C programs you can now write.

## Recap

**[04:34]** Pointers are addresses in registers; a[j] is a load from base + 4j.

**[04:40]** Recursion uses one stack frame per call.

**[04:44]** Strings are bytes ending in 0; .data can change, .rodata cannot.

**[04:49]** % and / go through libgcc and dominate programs like primes.

**[04:55]** Real C code runs at CPI 1.43 to 1.50 on your pipeline.

**[05:02]** Well done. You started with a single-cycle CPU, made it a pipeline, and now it runs real C programs. See you in the SoC course.
