# Lesson 1: What is the M extension?

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-1) (length 06:36), or `videos/m1_what_is_m.mp4` after `./render.sh`. Subtitles: `videos/m1_what_is_m.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Where we are
* `00:35` RISC-V is built from pieces
* `01:13` Life without M: libgcc
* `01:56` The same loop with M
* `02:21` The eight new instructions
* `03:02` How they are encoded
* `03:29` Your CPU today gets them wrong
* `04:04` What M will buy you
* `04:50` What changes in the CPU
* `05:29` The plan for this course
* `06:01` Recap

## Where we are

**[00:05]** Here is the road so far. In course one you built a five-stage pipeline. In course two you ran C programs on it. Then you built a small SoC around it, with a sixteen kilobyte data memory, an address decoder and an I/O port.

**[00:25]** Now we teach the CPU two things it cannot do yet: multiply and divide. That is what the M extension is about.

## RISC-V is built from pieces

**[00:35]** RISC-V is not one big instruction set. It is a small base, plus optional extensions, each named with a letter.

**[00:44]** Your CPU has the base, the letter I: forty or so instructions for adding, loading, storing and branching. Everything else is optional. A tiny controller may stop there. A phone processor has almost all of them.

**[01:00]** M adds integer multiply and divide. Once your CPU has it, its name changes from RV32I to RV32IM, and the compiler is allowed to use eight new instructions.

## Life without M: libgcc

rv32i, the digit loop of `print_int` (`build/sw/sum10/prog.dis`):

```
addi s2,zero,0
addi s3,sp,4
addi s5,zero,9
addi a1,zero,10
addi a0,s0,0
auipc ra,0x0
jalr ra,300(ra)   # __umodsi3
addi s2,s2,1
addi a5,a0,48
add s1,s3,s2
addi a0,s0,0
addi a1,zero,10
sb a5,-1(s1)
addi s4,s0,0
auipc ra,0x0
jalr ra,192(ra)   # __hidden___udivsi3
addi s0,a0,0
bltu s5,s4,a4
```

**[01:14]** Remember course two. Your CPU has no multiply and no divide, so gcc calls helper functions from libgcc instead. This is the digit loop of print int, the function that prints a number, compiled for RV32I.

**[01:29]** For every digit it calls two functions: umodsi3 for the remainder, and udivsi3 for the quotient. Each call does long division one bit at a time, in software.

**[01:42]** In course two you measured it: printing the number nine hundred eighty seven cost three hundred sixty four instructions. Three digits, two calls per digit, about sixty instructions per call.

## The same loop with M

rv32im, the same loop (`build/sw-rv32im/sum10/prog.dis`):

```
addi a3,zero,0
addi a1,sp,4
addi a2,zero,10
addi a7,zero,9
remu a4,a0,a2
addi a3,a3,1
add a5,a1,a3
addi a6,a0,0
addi a4,a4,48
sb a4,-1(a5)
divu a0,a0,a2
bltu a7,a6,88
```

**[01:56]** Now the same C code, compiled with march equals RV32IM. On the right, the calls are gone.

**[02:04]** remu computes the remainder, divu the quotient. One instruction each, right in the loop. The whole print int function shrinks from forty seven instructions to twenty five, and the program from one hundred forty three words to seventy six.

## The eight new instructions

**[02:22]** Here they are. Four multiplies and four divides. All eight are R-type, register with register, just like add and sub.

**[02:31]** Multiplying two 32-bit numbers gives a 64-bit result. mul gives you the low half. The three mulh instructions give the high half, and they differ in whether the operands are treated as signed or unsigned. Lesson two explains why that matters.

**[02:49]** div and divu give the quotient, rem and remu the remainder, again signed or unsigned. Notice the pattern: funct3 alone tells you which of the eight it is.

## How they are encoded

**[03:02]** All eight use the R-type opcode, 0110011, the same as add and sub. What tells them apart is funct7.

**[03:11]** add has funct7 all zeros. sub sets bit five of funct7. And every M instruction sets bit zero instead: funct7 equals 0000001.

**[03:21]** So decoding is easy: opcode 0110011 with funct7 0000001 means multiply or divide, and funct3 says which one.

## Your CPU today gets them wrong

From `code/aludec.v` (shortened): the ALU decoder only looks at `funct7[5]`.

**[03:30]** What would your CPU do with a mul today? Your ALU decoder looks only at bit five of funct7. For mul, that bit is zero.

**[03:41]** So mul quietly computes an add, and div computes an exclusive or. Six times seven gives thirteen. No error, no trap, just a wrong answer.

**[03:52]** That is why, until now, we always compiled with march equals RV32I. The compiler must never use an instruction your CPU does not really have.

## What M will buy you

| program | instructions rv32i | rv32im | cycles rv32i | rv32im |
|---|---|---|---|---|
| sum10 | 321 | 180 | 474 | 272 |
| strings | 958 | 853 | 1,439 | 1,293 |
| sort | 3,902 | 1,414 | 5,576 | 2,000 |
| fib | 2,358 | 627 | 3,285 | 807 |
| factorial | 7,708 | 1,848 | 11,298 | 2,542 |
| primes | 18,391 | 2,581 | 26,558 | 3,646 |

**[04:04]** How much does it help? These are your own C programs from course two, compiled both ways and run in simulation, with a multiply and divide unit that takes one cycle.

**[04:18]** Programs that hardly multiply barely change. strings is only ten percent faster.

**[04:24]** But primes, which uses the remainder operator in its inner loop, goes from eighteen thousand instructions to under three thousand. More than seven times faster, from one new feature.

**[04:36]** Keep the word one-cycle in mind. A fast divider is expensive, and in lesson six we will see what a realistic divider costs and still keep most of this gain.

## What changes in the CPU

**[04:51]** What has to change in your design? Less than you might think. Fetch, memory and write back stay exactly as they are.

**[05:00]** Decode needs one new control bit that says: this is a multiply or divide. Execute gets a new unit next to the ALU, and a mux that picks which result goes on.

**[05:14]** And because a good divider needs many cycles, the hazard unit learns a new trick: hold the pipeline while the divider works. That is the most interesting part, in lesson seven.

## The plan for this course

**[05:29]** Here is the plan. First the arithmetic itself: how multiplication works in binary, and the circuits that do it, from the simplest to the fastest.

**[05:40]** Then the same for division, including the special rules RISC-V has for dividing by zero.

**[05:47]** And finally your pipeline: which modules change, which signals connect where, the Verilog patterns you will need, and how we test it. You will write the RTL yourself, as before.

## Recap

**[06:01]** RISC-V = a base (I) plus optional extensions; M adds multiply and divide.

**[06:08]** 8 R-type instructions: opcode 0110011, funct7 0000001, funct3 picks the operation.

**[06:13]** Without M, gcc calls libgcc: about 60 instructions per divide.

**[06:18]** Today your CPU would compute mul as add, so we compile with rv32i.

**[06:24]** Changes: one control bit, a unit in EX, a mux, and a divider stall.

**[06:30]** In the next lesson: Binary multiplication, signed and unsigned.
