# Lesson 4: Start-up code, the stack, and printing

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-4) (length 05:35), or `videos/c4_startup_io.mp4` after `./render.sh`. Subtitles: `videos/c4_startup_io.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Before main(): crt0.S
* `01:24` The stack in action
* `02:32` No screen, no printf: memory-mapped I/O
* `03:35` Printing from C
* `04:23` Why your pipeline prints each character once
* `05:03` Recap

## Before main(): crt0.S

```asm
_start:
    la   sp, __stack_top     # 1. stack pointer
    la   t0, __bss_start     # 2. clear .bss
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main                # 3. run the program
    li   t0, 0x10000004      # 4. EXIT register
    sw   a0, 0(t0)
3:  j    3b
```

(the full file is `sw/crt0.S`)

**[00:05]** A C program believes the world is ready when main starts. The stack pointer points somewhere sensible, and global variables have their values. Somebody has to make that true. That somebody is crt0, the C run-time zero: about a dozen instructions that run first.

**[00:25]** After reset your PC is zero, and the linker script put underscore start exactly there. So this is the very first instruction your CPU executes.

**[00:36]** Step one: point the stack pointer at the top of RAM, address hex one four zero zero zero. la, load address, becomes auipc plus addi.

**[00:47]** Step two: a small loop writes zero into every word of bss, from bss start to bss end. The linker script told us those two addresses.

**[00:58]** Step three: call main. call is jal, it saves the return address in ra.

**[01:05]** Step four: when main returns, its return value is in a0. We store it to the EXIT address, and the testbench stops and prints it as the exit code.

**[01:18]** Just in case nothing is listening, the CPU then jumps to itself forever.

## The stack in action

```
11c: addi a5,zero,1
120: beq a0,a5,15c <factorial+0x40>
124: addi sp,sp,-16
128: sw s0,8(sp)
12c: addi s0,a0,0
130: addi a0,a0,-1
134: sw ra,12(sp)
138: auipc ra,0x0
13c: jalr ra,-28(ra)
140: addi a1,s0,0
144: auipc ra,0x0
148: jalr ra,168(ra)
14c: lw ra,12(sp)
150: lw s0,8(sp)
154: addi sp,sp,16
158: jalr zero,0(ra)
15c: addi a0,zero,1
160: jalr zero,0(ra)
```

**[01:25]** Why do we need a stack at all? Look at a recursive function, factorial, compiled. factorial calls factorial, which calls factorial again. Every call needs its own n and its own return address, and there is only one register called ra.

**[01:45]** On entry, the function moves sp down by sixteen bytes. That reserves a frame. It saves ra and s0 in it, the two values it must not lose.

**[01:59]** Each new call stacks a new frame below the last one. factorial of five calls factorial of four, then three, and so on. For factorial of ten that is ten frames, one hundred and sixty bytes of stack.

**[02:15]** On the way back each call multiplies, restores ra and s0 from its frame, moves sp up again and returns. The frames disappear in reverse order: last in, first out. That is why it is called a stack.

## No screen, no printf: memory-mapped I/O

**[02:33]** Now the big question. How does a program with no operating system print anything? There is no screen driver and no printf. The answer is a trick used by almost every computer: memory-mapped I/O.

**[02:48]** Every store your CPU makes carries an address. The address decoder looks at its top bits. Addresses starting with hex one zero zero zero zero go to RAM.

**[03:00]** But addresses starting with hex one zero zero zero zero zero zero zero do not go to memory. They go to devices. A store to CONSOLE prints one character. A store to EXIT stops the program. A load from CYCLES reads a clock counter.

**[03:19]** For the CPU it is an ordinary sw instruction. It has no idea it just printed something. All the magic is in the decoder, which lives in the testbench today and in your SoC tomorrow.

## Printing from C

```c
#define CONSOLE (*(volatile unsigned int *)0x10000000)
#define EXIT    (*(volatile unsigned int *)0x10000004)
#define CYCLES  (*(volatile unsigned int *)0x10000008)

static inline void put_char(char c) { CONSOLE = (unsigned char)c; }

void print(const char *s)
{
    while (*s)
        put_char(*s++);
}
```

(the full files are `sw/runtime.h` and `sw/runtime.c`)

**[03:35]** In C it looks like this, from sw slash runtime dot h.

**[03:41]** CONSOLE is the number hex one zero zero zero zero zero zero zero, turned into a pointer and read through it. Writing to CONSOLE becomes a store to that address.

**[03:54]** The word volatile is important. It tells the compiler: this is not normal memory, every single write matters. Without it, gcc could decide that writing to the same place many times is pointless and keep only the last character.

**[04:11]** print just walks through the string and sends one character at a time. print_int turns a number into digits, using divide by ten, so libgcc again.

## Why your pipeline prints each character once

**[04:24]** One last worry. Your pipeline fetches instructions it later throws away. What if a store to CONSOLE sits on the wrong path behind a taken branch? Would it print a wrong character?

**[04:38]** No. A store does its write in the MEM stage. Flushes only clear IF slash ID and ID slash EX, so a wrong-path store is always thrown away before it reaches MEM. And a stall never repeats the MEM stage. So every store, and every character, happens exactly once. Your hazard design already made I/O safe.

## Recap

**[05:03]** crt0.S: set sp, clear .bss, call main, write the result to EXIT.

**[05:09]** Each function call gets a stack frame for ra and saved registers.

**[05:14]** MMIO: some addresses are devices, not memory (CONSOLE, EXIT, CYCLES).

**[05:19]** volatile makes the compiler keep every device access.

**[05:23]** Stores happen in MEM, and the pipeline never repeats or misses one.

**[05:29]** In the next lesson: Example: the sum of 10 numbers.
