# Lesson 5: Example: the sum of 10 numbers

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-5) (length 04:23), or `videos/c5_sum_example.mp4` after `./render.sh`. Subtitles: `videos/c5_sum_example.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Step 1: write the program
* `00:34` Step 2: build it
* `00:53` Step 3: look inside
* `01:22` Step 4: run it on your CPU
* `01:44` Where do 57 instructions and 85 cycles come from?
* `02:44` Step 5: print the answer
* `03:27` Try it yourself
* `03:55` Recap

## Step 1: write the program

`sw/examples/sum10_exit.c`:

```c
int numbers[10] =
    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];
    return sum;                     /* exit code 55 */
}
```

**[00:05]** Time to put everything together. Here is our first real C program for your CPU, sw slash examples slash sum10 underscore exit dot c. It adds ten numbers and returns the sum. No printing yet: the answer comes back as the exit code.

**[00:24]** Notice that it does not include anything. It needs no library at all, only the start-up code that calls main.

## Step 2: build it

**[00:34]** Build it with one command. The script compiles, links, and writes four files.

**[00:40]** The report says dot text is one hundred bytes: twenty-five instructions. And dot data is forty bytes: our ten numbers, four bytes each. Exactly what we expect.

## Step 3: look inside

`build/sw/sum10_exit/prog.dis`:

```
  0: auipc sp,0x14
  4: addi sp,sp,0
  8: auipc t0,0x10
  c: addi t0,t0,32
 10: auipc t1,0x10
 14: addi t1,t1,24
 18: bgeu t0,t1,28 <_start+0x28>
 1c: sw zero,0(t0)
 20: addi t0,t0,4
 24: jal zero,18 <_start+0x18>
 28: auipc ra,0x0
 2c: jalr ra,24(ra)
 30: lui t0,0x10000
 34: addi t0,t0,4
 38: sw a0,0(t0)
 3c: jal zero,3c <_start+0x3c>

 40: lui a5,0x10
 44: addi a5,a5,0
 48: addi a3,a5,40
 4c: addi a0,zero,0
 50: lw a4,0(a5)
 54: addi a5,a5,4
 58: add a0,a0,a4
 5c: bne a5,a3,50 <main+0x10>
 60: jalr zero,0(ra)
```

**[00:53]** prog dot dis is the disassembly: the whole program, every single instruction your CPU will see. All twenty-five of them fit on one screen.

**[01:04]** The first sixteen are crt0, from lesson four: stack pointer, the bss loop, call main, and the store to EXIT.

**[01:13]** The last nine are main, from lesson two. That is the entire program. Nothing hidden, no operating system.

## Step 4: run it on your CPU

**[01:22]** Now run it. The script runs the program on your pipelined CPU and on the frozen single-cycle CPU, and checks that both give the same result.

**[01:34]** Exit code fifty-five. One plus two plus three, up to ten, is fifty-five. Your pipelined CPU just ran its first C program.

## Where do 57 instructions and 85 cycles come from?

**[01:45]** Let's check every number, because you can. crt0 runs nine instructions before main. The bss is empty, so its loop exits at once.

**[01:55]** main: four to set up, ten loop rounds of four instructions, and the return. Forty five. Then three more in crt0 to write the exit code. Fifty-seven.

**[02:07]** And the eighty-five cycles? Fifty-seven for the instructions, plus four to fill the pipeline at the start.

**[02:15]** Plus two for every flush from course one. One taken bgeu in crt0, the call and the return, and the loop branch, taken nine times. Twelve flushes, twenty-four cycles. Fifty-seven plus four plus twenty-four is exactly eighty-five.

**[02:31]** There is no load-use stall here, because gcc placed the add two instructions after the load. Everything you learned about hazards shows up in a real C program.

## Step 5: print the answer

`sw/examples/sum10.c`:

```c
#include "runtime.h"

int numbers[10] =
    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];

    print("sum of 1..10 = ");
    print_int(sum);
    print("\n");
    return 0;
}
```

**[02:45]** Exit codes are a little boring. sum10 dot c includes runtime dot h and prints the result with print and print_int.

**[02:54]** And there it is: sum of one to ten equals fifty-five, printed by your CPU, one character at a time, through the CONSOLE address.

**[03:05]** Look at the cost though. Three hundred and twenty-one instructions instead of fifty-seven, and the adding did not change. The rest is printing: a few instructions for every character, and print_int needs divide by ten to turn fifty-five into the characters five and five. Divide comes from libgcc, in software.

## Try it yourself

**[03:27]** Now it is your turn. Copy sum10 dot c to a new file in sw slash examples, change it, and run it with run_c dot sh and its name. Here are five ideas, from easy to a little harder.

**[03:44]** For the last one: read CYCLES into a variable before and after the loop, and print the difference. Your program measures itself.

## Recap

**[03:55]** sw/build.sh compiles and links; prog.dis shows every instruction.

**[03:59]** .test/run_c.sh runs it on both CPUs and checks they agree.

**[04:04]** sum10_exit: 57 instructions, 85 cycles, exit code 55.

**[04:08]** Every extra cycle is a pipeline fill or a branch/jump flush.

**[04:13]** Printing numbers costs more than the sum: division in software.

**[04:18]** In the next lesson: Bigger C programs.
