# Lesson 4: Machine mode and the trap CSRs

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-4) (length 09:02), or `videos/t4_machine_mode.mp4` after `./render.sh`. Subtitles: `videos/t4_machine_mode.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Privilege modes in one minute
* `00:39` mstatus: the global switch
* `01:25` mtvec: where to go
* `02:08` mepc, mcause, mtval: where and why
* `03:06` mie and mip: which interrupts
* `04:13` Trap entry: one clock edge
* `05:13` A real run, step by step
* `06:14` Plus four, or not
* `07:10` Why MIE is cleared on entry
* `08:24` Recap

## Privilege modes in one minute

**[00:06]** RISC-V defines privilege modes. Machine mode can do everything. Supervisor mode is meant for an operating system kernel, user mode for application programs. Each mode may only touch the CSRs of its own level and below.

**[00:22]** Only machine mode is required. A small core for bare-metal programs, like ours, runs in machine mode all the time. So every CSR in this course starts with the letter m, and every trap goes to machine mode.

## mstatus: the global switch

**[00:40]** Let us meet the registers one by one, starting with mstatus, at 0x300. It has many fields for the larger modes. We need three of them.

**[00:51]** MIE, bit three, is the global interrupt switch. When it is zero, no interrupt is taken at all. Exceptions still happen: an illegal instruction cannot be switched off.

**[01:03]** MPIE, bit seven, is where the hardware keeps the old value of MIE while a trap is being handled. And MPP, bits twelve and eleven, remembers the mode before the trap. With only machine mode it is fixed at one one. You can wire it as a constant.

## mtvec: where to go

**[01:26]** mtvec, at 0x305, holds the address of the trap handler. Its two lowest bits are used for something else, the mode, so the handler must start at a multiple of four.

**[01:39]** Mode zero, direct: every trap, exception or interrupt, jumps to the same address. Mode one, vectored: interrupts jump to an entry in a table, one per cause, which saves the handler a few instructions.

**[01:54]** We choose direct mode. It is the simplest hardware, one address, and the handler finds out the reason by reading mcause. A single mux input, instead of an adder.

## mepc, mcause, mtval: where and why

**[02:08]** When a trap is taken, mepc, at 0x341, receives the address of the instruction that was interrupted or that caused the exception. mcause, at 0x342, receives the reason: bit thirty one says interrupt or not, the rest is a code.

| interrupt | code | cause | ours |
|---|---|---|---|
| 0 | 2 | illegal instruction | yes |
| 0 | 3 | breakpoint (ebreak) | yes |
| 0 | 11 | ecall from machine mode | yes |
| 0 | 0, 4, 6 | misaligned fetch, load, store | no |
| 1 | 7 | machine timer interrupt | yes |
| 1 | 11 | machine external interrupt | yes |
| 1 | 3 | machine software interrupt | no |

**[02:26]** Here are the codes that matter to us. Exceptions, with bit thirty one clear: two is an illegal instruction, three a breakpoint, eleven an ecall from machine mode.

**[02:38]** Misaligned accesses have their own codes, but your design does not produce them. Interrupts, with bit thirty one set: seven is the machine timer, eleven the machine external interrupt, which for us is the UART.

**[02:53]** Finally mtval, at 0x343, can hold extra information, such as the bad instruction. The specification allows it to be always zero, and that is what we will do.

## mie and mip: which interrupts

**[03:07]** Two registers with the same layout decide which interrupt may fire. mip, interrupt pending, at 0x344, shows which devices are asking right now. mie, interrupt enable, at 0x304, says which of them we are willing to hear.

**[03:23]** Bit seven is the timer, bit eleven the external interrupt, bit three a software interrupt between cores, which we do not need. In your design the two mip bits are simply wires: irq_timer and irq_ext, coming from the devices.

**[03:40]** So an interrupt is taken when the global switch MIE is one and at least one bit is set in both mie and mip. Three switches in a row: the device asks, the program allows this device, the program allows interrupts at all.

**[03:59]** One more, mscratch at 0x340, is a plain read and write register. It gives a handler a safe place to keep one value, for example a pointer to a save area.

## Trap entry: one clock edge

**[04:14]** Now the heart of it. When the hardware takes a trap, five things happen, all at the same clock edge.

**[04:23]** mepc receives the PC of the instruction. mcause receives the reason.

**[04:28]** MPIE receives the current MIE, and MIE becomes zero, so the handler starts with interrupts switched off. And the PC receives mtvec: the next instruction fetched is the first instruction of the handler.

**[04:43]** The way back is one instruction, mret. It does the opposite: the PC receives mepc, MIE gets back its saved value from MPIE, and MPIE is set to one.

**[04:56]** Notice that nothing here saves the thirty two general registers. The hardware saves only what it is about to destroy: the PC and the interrupt switch. Everything else is the software's job, which is the subject of lesson five.

Trap entry (one clock edge): `mepc <- PC`, `mcause <- cause`, `MPIE <- MIE`, `MIE <- 0`, `PC <- mtvec`.

`mret`: `PC <- mepc`, `MIE <- MPIE`, `MPIE <- 1`.

## A real run, step by step

From `data/trap_test.S` (a test program) and `data/trap_trace.txt` (a run on the reference design with traps taken in EX):

```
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

**[05:14]** Let us watch real traps. This is part of a test program from the data folder, and next to it the trace of a run on a reference copy of the pipeline that implements exactly what we have described.

**[05:31]** At address 0x18 the program contains the word zero. That is not a valid instruction. At cycle nine the trap is taken: mepc becomes 0x18, mcause becomes two, illegal instruction.

**[05:44]** The handler reads mcause. Bit thirty one is clear, so it is an exception. It reports the cause, two, adds four to mepc and executes mret. At cycle eighteen the PC is back at 0x1c.

**[05:59]** At 0x1c sits an ecall: trap, cause eleven, back to 0x20. At 0x20 an ebreak: cause three, back to 0x24. Three different exceptions, one handler, and the program continues after each one.

## Plus four, or not

**[06:15]** Why did the handler add four? For both kinds of trap, mepc names the same instruction: the one in charge when the trap was taken. What differs is whether that instruction should run again.

**[06:30]** An ecall or an illegal word is itself the reason for the trap. Return to it, and it traps again, forever. So the handler moves mepc on by four, to the next instruction.

**[06:44]** An interrupted instruction, on the other hand, never ran. It must run after the handler, so mepc stays as it is.

**[06:54]** The same trace shows it. The timer interrupt was taken with mepc 0xa0, and mret went back to 0xa0, not 0xa4. Why it arrived fifteen cycles after the timer fired is a story for lesson six.

## Why MIE is cleared on entry

**[07:11]** One last detail: why does the hardware clear MIE when it takes a trap? Follow a UART interrupt.

**[07:19]** A byte arrives, rx_valid becomes one, and so does the external pending bit. Interrupts are enabled, so the trap is taken.

**[07:28]** Our interrupt lines are levels, not pulses. The pending bit stays one until the handler tells the UART that the byte has been taken. If MIE were still one, the handler's first instruction would be interrupted by the same request, again and again.

**[07:47]** Clearing MIE gives the handler time to deal with the device. mret restores MIE from MPIE as it returns.

**[07:56]** And here is a question to think about. Suppose the handler forgets to clear rx_valid. What happens right after mret? Pause and work it out.

**[08:09]** mret sets MIE back to one, the pending bit is still one, so the trap is taken again at once. The program never gets past its next instruction: the handler runs forever, for one byte.

## Recap

**[08:25]** our CPU always runs in machine mode

**[08:29]** mstatus: MIE is the global switch, MPIE keeps its old value

**[08:34]** mtvec: the handler address, direct mode

**[08:37]** mepc: which instruction. mcause: why

**[08:40]** an interrupt fires when MIE is set and mie and mip share a bit

**[08:46]** trap entry: five changes at one clock edge. mret undoes them

**[08:52]** exceptions return to mepc plus four, interrupts to mepc

**[08:56]** In the next lesson: The software side: handlers in C.
