# Lesson 1: Where we are, and what is missing

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-1) (length 07:19), or `videos/t1_where_we_are.mp4` after `./render.sh`. Subtitles: `videos/t1_where_we_are.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` The machine you built
* `01:13` Gap 1: the CPU can only wait by looping
* `03:16` Gap 2: mistakes go unnoticed
* `04:21` Gap 3: no sense of time, no way to ask for help
* `04:58` The cure: the trap
* `05:45` The road through this course
* `06:46` Recap

## The machine you built

**[00:06]** Let us begin by looking at what you have built. This is your system on a chip, exactly as it is in soc dot v today.

**[00:17]** In the middle, a five-stage pipelined processor that implements RV32IM: the base integer instructions, plus multiply and divide.

**[00:26]** On the left, the instruction memory, five hundred twelve words, which now has a write port. On the right, a data bus with an address decoder, sixteen kilobytes of data memory, your UART at 0x1000_1000, and a small I/O port.

**[00:43]** And it does not only live in simulation. It runs on the PYNQ-Z2 board. A bootloader that you wrote in C receives a program over the serial line, stores it in instruction memory, and jumps to it.

**[00:59]** That is a real computer. But if we look closely, we find three things that every practical computer can do, and yours cannot. This lesson is about those three gaps.

## Gap 1: the CPU can only wait by looping

`sw/examples/echo.c`:

```c
#include "runtime.h"

int main(void) {

  print("second example \n");
  for (;;) {
    int c = get_char();
    if (c >= 'a' && c <= 'z')
      c = c - 32;
    put_char(c);
  }

  return 0;
}
```

**[01:14]** Here is the echo program from the examples. It waits for a character, turns lower case into upper case, and sends it back.

**[01:24]** The interesting line is get char. How does the program wait for a key? Let us look at what the compiler made of it.

The polling loop from `data/echo_main.dis`:

```
 bc: lw a5,0(a4)
 c0: andi a5,a5,2
 c4: beq a5,zero,bc
```

**[01:35]** Three instructions. Load the UART status register. Keep only bit one, receive valid. If it is zero, branch back and load again.

**[01:45]** This is called polling. The processor asks the device, again and again: do you have something for me? Do you have something for me now?

**[01:56]** Let us follow one pass of this loop through your pipeline, cycle by cycle.

**[02:03]** The and-immediate needs the loaded value, so it waits one cycle in decode: the load-use stall your hazard unit inserts.

**[02:12]** The branch is resolved in execute, in cycle six. It is taken, so the two instructions fetched behind it are flushed.

**[02:21]** And in cycle seven the same load is fetched again. One pass costs six cycles, and only three of them do anything.

**[02:32]** How often does it go round? I measured it on your SoC in simulation, with the UART at 115200 baud and the clock at fifty megahertz, exactly as on the board.

**[02:46]** For one single character, the loop ran 692 times. That is 4132 clock cycles, about six cycles per pass, just to learn that a key was pressed.

**[02:58]** Waste is only half of the problem. The deeper problem is that during all this time the processor can do nothing else. It cannot blink an LED, it cannot compute, it cannot watch a second device. Its attention belongs to one loop.

## Gap 2: mistakes go unnoticed

**[03:17]** Second gap. Suppose the processor fetches the word zero. Every bit is zero. Is that an instruction?

**[03:25]** No. Its opcode, the lowest seven bits, is all zeros, and RISC-V defines no instruction with that opcode. In fact, the all-zero word is deliberately illegal, so that running into empty memory can be caught.

The `default:` row of `code/maindec.v`:

```verilog
    default: begin //unknown
      RegWrite = 0; ImmSrc = 3'b000; ALUSrc = 1'b0; MemWrite = 0;
      ResultSrc = 3'b000; Branch = 0; ALUOp = 2'b00; Jump = 0;
      end
```

**[03:40]** So what does your CPU do with it? Look at the default row of your main decoder. Register write zero, memory write zero, no branch, no jump.

**[03:52]** Nothing is written anywhere. The illegal word quietly behaves like a no-op, and the processor fetches the next word, and the next.

**[04:02]** Imagine a bad function pointer, or a jump into data. Your CPU slides through garbage, and the only symptom you ever see is a wrong answer, much later. A real machine stops at once and reports two facts: what went wrong, and where.

## Gap 3: no sense of time, no way to ask for help

**[04:22]** The third gap is really two. First, time. Your SoC has no timer. If a program wants to wait one second, it runs an empty loop whose length you counted by hand.

**[04:36]** The cycle counter in runtime dot h is a testbench device: in simulation it works, on the board it reads zero.

**[04:45]** Second, help. The instruction ecall is how a program asks an operating system for a service. On your CPU, there is simply nowhere for it to go.

## The cure: the trap

**[04:59]** All three gaps have the same cure. We need a way for the hardware to stop the normal flow of a program, jump to a known piece of code, and later come back as if nothing had happened.

**[05:15]** That mechanism is called a trap. The hardware jumps to a handler, and it remembers two things: where the program was, and why it was stopped.

**[05:27]** When the handler is done, one special instruction returns to exactly that place.

**[05:33]** A key arriving, an illegal instruction, a timer reaching its alarm, a program asking for help: all of them become traps, handled by the same machinery.

## The road through this course

**[05:45]** Here is our road. First the idea: why interrupts, and when polling is still the right choice. Then the instructions that reach the control and status registers, the extension called Zicsr.

**[05:59]** Then the registers of machine mode, and the software that runs when a trap happens.

**[06:06]** And then the heart of the matter for a computer architect: how to take a trap precisely in a pipeline with five instructions in flight. We finish with the plan for your hardware and the tests that will check it.

**[06:23]** As always, you write the Verilog. The course gives you the decisions and the reasons behind them, in five steps, nine A to nine E.

**[06:34]** Before we continue, a question for you. Think of one program you would write if your processor could pay attention to two things at once.

## Recap

**[06:47]** Your SoC runs RV32IM programs on the board, loaded by your bootloader.

**[06:52]** Polling one character costs 692 passes, 4132 cycles, and all of the CPU's attention.

**[06:59]** An illegal word such as 0x00000000 runs as a nop: errors go unnoticed.

**[07:05]** No timer, and ecall has nowhere to go.

**[07:09]** The cure for all three is one mechanism: the trap.

**[07:14]** In the next lesson: Polling versus interrupts.
