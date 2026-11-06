# Lesson 2: From C to instructions: the compiler

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-2) (length 05:29), or `videos/c2_compiler.mp4` after `./render.sh`. Subtitles: `videos/c2_compiler.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Talking to the compiler
* `01:34` C becomes assembly
* `02:46` Registers get names
* `03:52` Missing instructions: libgcc
* `05:03` Recap

## Talking to the compiler

**[00:06]** Everything starts with one command. This is gcc, the GNU C compiler, built for RISC-V. The long name says what it makes: code for a RISC-V machine with no operating system, an elf file.

**[00:20]** march means machine architecture. rv32i is exactly what your CPU has: 32-bit RISC-V, base integer instructions only. No multiply, no divide, no floating point. The compiler must not use anything else.

**[00:34]** O2 asks for well optimised code, like a real program would use.

**[00:40]** These three say: there is no operating system. No standard library, so no printf and no malloc, and no default start-up code. We bring our own, in lessons three and four.

**[00:53]** T names the linker script: the memory map. Lesson three.

**[00:58]** These are the files that are compiled and linked together: the start-up code, a tiny print library, and your program.

**[01:07]** And l gcc adds libgcc, a library of helper functions. We will see why your CPU needs it at the end of this lesson.

```bash
riscv64-unknown-elf-gcc
    -march=rv32i -mabi=ilp32
    -O2
    -ffreestanding -nostdlib -nostartfiles
    -T sw/link.ld
    sw/crt0.S sw/runtime.c sum10.c
    -lgcc
    -o prog.elf
```

**[01:19]** You will not type all that. The script sw slash build dot sh runs it for you, plus the steps after it, and prints how big each part of the program came out.

## C becomes assembly

```c
int numbers[10] =
    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];
    return sum;
}
```

compiles to (`build/sw/sum10_exit/prog.dis`):

```
 54: lui a5,0x10
 58: addi a5,a5,0
 5c: addi a3,a5,40
 60: addi a0,zero,0
 64: lw a4,0(a5)
 68: addi a5,a5,4
 6c: add a0,a0,a4
 70: bne a5,a3,64 <main+0x10>
 74: jalr zero,0(ra)
```

**[01:34]** Let's take the smallest program in the course: add ten numbers and return the sum. On the left the C code, on the right exactly what gcc made of main. Nine instructions.

**[01:48]** The array lives in memory at address hex one zero zero zero zero. lui and addi put that address into register a5.

**[01:58]** sum starts at zero. gcc keeps it in register a0, because a0 is also where the return value has to go.

**[02:08]** The loop body: lw loads one number into a4, and add adds it to the sum.

**[02:15]** And the loop itself. Clever: gcc does not count i from 0 to 10. It moves a pointer four bytes at a time and stops when it reaches the end of the array, forty bytes further. Same result, fewer instructions.

**[02:33]** return sum: the sum is already in a0, so all that is left is to jump back to whoever called main. That is jalr with the return address register, ra.

## Registers get names

**[02:47]** Did you notice the names a5, a0, ra? Those are your registers x1 to x31, with nicknames. The hardware does not care, they are just numbers. The nicknames come from a rulebook called the ABI, which every compiler follows.

**[03:04]** Arguments go into a0 to a7. A function's first argument is in a0, the second in a1, and so on. The return value comes back in a0.

**[03:16]** ra holds the return address: where to continue when the function is done.

**[03:22]** sp, the stack pointer, points at the stack: the memory where functions keep their local data. Lesson four.

**[03:30]** s registers are saved: a function that uses them must restore them before returning. t registers are temporaries that anyone may overwrite.

**[03:40]** Because every compiled function follows these rules, your code, the start-up code and library functions can all call each other without knowing anything else about each other.

## Missing instructions: libgcc

**[03:53]** Now a problem. In C you can write a times b, or a divided by b. But rv32i has no multiply and no divide instruction. Your ALU cannot do them.

**[04:06]** So when gcc sees a multiplication, it calls a function instead: underscore underscore mulsi3, multiply single integers. It comes from libgcc, the helper library we linked with l gcc.

```
240: addi a2,a0,0
244: addi a0,zero,0
248: andi a3,a1,1
24c: beq a3,zero,254 <__mulsi3+0x14>
250: add a0,a0,a2
254: srli a1,a1,0x1
258: slli a2,a2,0x1
25c: bne a1,zero,248 <__mulsi3+0x8>
260: jalr zero,0(ra)
```

**[04:20]** Here is that helper, from the real program. It is long multiplication like you learned in school, but in binary. For every bit of the second number, add the first one if the bit is set, then shift. Built only from instructions your CPU has.

**[04:39]** It works, but it costs time: a few instructions for every bit instead of one instruction. Division is the same story with underscore underscore divsi3 and modsi3. Printing a number needs divide by ten, so even our print function uses libgcc. Adding the M extension to the CPU would fix this one day.

## Recap

**[05:03]** gcc -march=rv32i: only the instructions your CPU has.

**[05:07]** -ffreestanding -nostdlib: no OS, no printf; we bring start-up code and print.

**[05:13]** a0..a7 arguments, a0 return value, ra return address, sp stack pointer.

**[05:18]** No mul/div instructions: libgcc's __mulsi3, __divsi3 do it in software.

**[05:23]** In the next lesson: Memory: where everything lives.
