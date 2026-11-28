# Lesson 8: Testing, the board demo, and your steps

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-8) (length 09:00), or `videos/t8_testing_steps.mp4` after `./render.sh`. Subtitles: `videos/t8_testing_steps.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` How you will know it works
* `01:01` What test-csr will check
* `01:43` What test-trap will check
* `02:43` Interrupts at the worst moments
* `03:36` One of them, cycle by cycle
* `04:43` Nested traps
* `05:20` The goal on the board
* `06:00` Your steps
* `07:03` Before you write any Verilog
* `07:49` Where this leads
* `08:10` Recap

## How you will know it works

**[00:06]** This is the last lesson. We close the way every step of this project has closed: with tests. As before, you write the hardware, and I write the testbenches.

**[00:19]** The first tests your CSR unit on its own, outside the pipeline.

**[00:24]** The second runs a program on the whole CPU that traps on purpose, again and again.

**[00:32]** The third is the cruel one. It aims timer interrupts at the most awkward moments in the pipeline.

**[00:40]** And the C programs, the interrupt driven echo and a timer program, run next to every program you already have. Nothing that worked before may break.

**[00:51]** These tests do not exist yet. I will write them, and they will be waiting for you at each step.

## What test-csr will check

**[01:02]** First, the six instructions: the old value to rd, the new value into the CSR, in one step.

**[01:10]** Then the rule you will most likely forget: set and clear with x0 as the source are pure reads.

**[01:19]** A write to a CSR whose top two address bits are one, one, is illegal.

**[01:26]** So is any address you did not implement. Trapping, instead of returning zero, lets software find out what your CPU supports.

**[01:35]** And the counters. minstret counts only instructions that complete: bubbles and flushed instructions must not count.

## What test-trap will check

Reference run of `data/trap_test.S` (`data/trap_trace.txt`):

```
# reference run of data/trap_test.S (TRAP = taken in EX; result = sw to 0x1000_0010)
cycle     9  TRAP  mepc<=00000018 cause=00000002
cycle    15  result 00000002
cycle    18  MRET  -> 0000001c
cycle    21  TRAP  mepc<=0000001c cause=0000000b
cycle    27  result 0000000b
cycle    30  MRET  -> 00000020
cycle    33  TRAP  mepc<=00000020 cause=00000003
cycle    39  result 00000003
cycle    42  MRET  -> 00000024
cycle    52  result 000000f0
cycle    53  result 000000ff
cycle    54  result 000000fc
cycle    54  TRAP  mepc<=00000048 cause=00000002
cycle    60  result 00000002
cycle    63  MRET  -> 0000004c
cycle    72  result 0000006a
cycle   290  TRAP  mepc<=000000a0 cause=80000007  (the timer interrupt rose at cycle 275)
cycle   293  handler first instruction in EX
cycle   298  result 80000007
cycle   303  MRET  -> 000000a0
cycle   309  result 00000001
EXIT 0 at cycle 313
```

**[01:44]** For the trap test, we already know the right answers. This is a reference run of the test program on the reference design, cycle by cycle.

**[01:55]** The program starts with the word zero at address 0x18. That must trap with cause two, illegal instruction, and mepc must be 0x18. The handler adds four and returns to 0x1c.

**[02:09]** There sits an ecall, cause eleven, then an ebreak, cause three. Then it sets and clears bits in mscratch and checks the values that come back: 0xf0, 0xff, and 0xfc.

**[02:22]** It writes to the read-only cycle counter: that must trap as illegal. And it uses a CSR value in the very next instruction, to check that forwarding works in both directions.

**[02:36]** The cycle numbers may differ slightly with your design. The values may not.

## Interrupts at the worst moments

**[02:43]** Now the interrupt test. In lesson six you saw why a pipeline makes interrupts hard. The test aims at each of those moments on purpose.

**[02:55]** A bubble has no program counter: your valid bit must hold the interrupt back.

**[03:01]** A load with a dependent instruction behind it: the stall and the trap collide, and the trap must win.

**[03:10]** A taken branch: mepc is the branch itself, and it runs again after mret.

**[03:16]** A divide in the middle of its thirty three cycles: our design waits.

**[03:22]** A CSR write: if it is the victim, the write must not happen.

**[03:28]** And interrupts back to back: MIE is cleared on entry, so the handler never interrupts itself.

## One of them, cycle by cycle

**[03:37]** Here is the second case, drawn out. The load from the test program is in the execute stage, and the add behind it needs the loaded value: a load-use stall is coming.

**[03:51]** In cycle three the timer interrupt arrives. The load is a valid instruction in EX, so it becomes the victim: mepc gets 0x90, the address of the load.

**[04:03]** The trap wins over the stall. The load does not go on to the memory stage, and the add and the next instruction are flushed. None of them leaves any trace.

**[04:17]** In cycle four the PC already points at the handler. Its first instruction reaches EX in cycle six, three cycles after the interrupt: the same three cycles we measured on the reference design.

**[04:31]** After mret, the load at 0x90 runs again from the start, and this time the stall happens as usual. The program never knows it was interrupted.

## Nested traps

**[04:44]** One more corner, and this one is about software. What if the handler itself traps? Say it executes an ecall.

**[04:53]** The trap overwrites mepc with the address inside the handler. The address in main, the only way home, is gone.

**[05:02]** After two mrets, the program is lost. Real operating systems handle this by saving mepc and mcause on the stack before anything can trap again. Our handlers are small, so the rule is simpler: a handler must never trap.

## The goal on the board

**[05:21]** Now the goal for the board. This is the system you will have at the end: the timer at 0x1000_2000, and two interrupt wires into the core.

**[05:33]** Three things at once, on one core. LED zero blinks, driven only by the timer interrupt.

**[05:40]** Every key you type comes back in upper case, driven only by the receive interrupt.

**[05:47]** And main does its own work: it counts prime numbers and never looks at a device. That is the whole point of this course, in one demo.

## Your steps

| Step | You write | Done when |
|---|---|---|
| 9a | `csr.v`: the Zicsr instructions, `mcycle`, `minstret` | `make test-csr` passes, C code reads the cycle count |
| 9b | `mstatus`, `mtvec`, `mepc`, `mcause`, `mtval`; `ecall`, `ebreak`, `mret`; illegal instruction | a test program traps, its handler runs, `mret` returns to the right place |
| 9c | precise traps in the pipeline: valid bits, flushes, priorities | a trap right after a load, a branch or a divide still gives the correct `mepc` |
| 9d | `timer.v` (`mtime`/`mtimecmp`) and the timer interrupt | a C program blinks LED 0 from an interrupt, in simulation and on the board |
| 9e | the UART receive interrupt | the echo program no longer polls |

**[06:00]** Here is the plan, in five steps, each small enough to finish and test on its own.

**[06:08]** Step 9a: the CSR unit and the six instructions, with the two counters. Done when the unit test passes and a C program can read the cycle count.

**[06:21]** Step 9b: the trap registers, ecall, ebreak, mret, and the illegal instruction check. Done when a test program traps, its handler runs, and mret comes back to the right place.

**[06:34]** Step 9c: making traps precise in the pipeline. Valid bits, flushes, priorities. Done when a trap right after a load, a branch or a divide still gives the correct mepc.

**[06:47]** Step 9d: the timer and its interrupt. Done when LED zero blinks from an interrupt, in simulation and on the board.

**[06:56]** Step 9e: the UART receive interrupt. Done when the echo program no longer polls.

## Before you write any Verilog

**[07:04]** Before our last session, I asked you four questions. You have now seen everything you need to answer them.

**[07:13]** Which stage owns the CSRs. Which value of rs1 a CSR write must use. Think of an addi right before a csrw. And which funct3 bit picks the immediate.

**[07:25]** How minstret can tell a real instruction from a bubble. And what the main decoder's row for the SYSTEM opcode should look like.

**[07:36]** Write your answers down before you write any Verilog, and send them to me. A design you can explain in four sentences is a design you can build.

## Where this leads

**[07:49]** Traps open doors. With a timer tick, a small operating system can switch between tasks.

**[07:56]** A bug stops the machine and tells you where.

**[08:00]** mcycle measures real time on the board.

**[08:04]** And the roadmap continues: branch prediction, and the official compliance tests.

## Recap

**[08:10]** Four tests will be waiting: test-csr, test-trap, test-irq, and the C programs

**[08:16]** Interrupts must be tested at the worst moments: bubbles, stalls, branches, divides

**[08:22]** A handler must never trap: a second trap overwrites mepc

**[08:27]** The goal: timer, UART and main working at once on the PYNQ-Z2

**[08:32]** Five steps, 9a to 9e, each finished and tested on its own

**[08:39]** When we started, your CPU could only add and branch. Soon it will stop, answer the world, and come back exactly where it was. That is what makes a processor a computer. Thank you for following this course. Now go and build it.
