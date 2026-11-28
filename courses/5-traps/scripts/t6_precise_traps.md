# Lesson 6: Precise traps in a pipeline

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-6) (length 07:30), or `videos/t6_precise_traps.mp4` after `./render.sh`. Subtitles: `videos/t6_precise_traps.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Five instructions in flight
* `01:02` Where each problem is found
* `01:28` Which stage takes the trap?
* `02:16` A trap is a taken branch, plus three things
* `03:12` Interrupts pick a victim
* `03:47` Bubbles have no PC
* `04:33` Priorities: a trap beats a branch and a stall
* `05:17` The divider
* `05:49` CSR instructions live in EX too
* `06:12` Latency, measured
* `06:50` Recap

## Five instructions in flight

**[00:06]** In a single-cycle CPU a trap is easy: one instruction runs, you stop it, you jump. In your pipeline, five instructions are in flight at once, each one partly done.

**[00:19]** Older ones on the right, younger ones on the left. The ecall in execute must trap. What should happen to the other four?

**[00:29]** The trap must be precise. Three conditions.

**[00:33]** One: every older instruction completes normally.

**[00:36]** Two: the trapping instruction and everything younger has no effect at all, as if never fetched.

**[00:44]** Three: mepc names exactly the trapping instruction, so mret can resume as if nothing happened.

**Precise trap:** older instructions complete; the trapping one and all younger ones have no effect; `mepc` = the address of the trapping instruction.

**[00:50]** Some early fast machines gave up and reported imprecise interrupts. Doing it right became a classic problem, studied by Smith and Pleszkun in 1985.

## Where each problem is found

**[01:02]** First, where is each problem discovered?

**[01:05]** Fetch: nothing, your PC is always a multiple of four.

**[01:10]** Decode recognises an illegal word, ecall, ebreak and mret.

**[01:15]** Execute finds an unknown CSR address, and it is where we will let interrupts in.

**[01:22]** Memory and write back: nothing, your loads and stores never fault.

## Which stage takes the trap?

**[01:28]** Now the decision. A later stage sees more problems, but throws away more work and reacts more slowly.

**[01:36]** Decode looks tempting, but your branches resolve in execute. The branch in front of an ecall may still be taken, and then the ecall is on the wrong path. Trapping on it would be a bug.

**[01:52]** In execute every older branch is already resolved: the instruction is truly part of the program.

**[01:59]** Memory and write back only pay off if loads or stores can fault. Yours cannot.

**[02:06]** So: take every trap in execute. The earliest stage on the right path, and the latest where anything can go wrong.

**Decision:** take every trap (exceptions and interrupts) in EX. ID is not safe: an older branch is resolved in EX and may make the instruction in ID a wrong-path instruction. MEM and WB would only help if loads and stores could fault.

## A trap is a taken branch, plus three things

**[02:17]** Cycle by cycle: two older instructions, the ecall, and two younger ones behind it.

**[02:25]** In cycle five the ecall is in execute and the trap is taken. The older two, in memory and write back, simply finish.

**[02:35]** The younger two are thrown away, exactly as for a taken branch: FlushD and FlushE.

**[02:42]** In cycle six the handler is fetched from mtvec.

**[02:46]** So a trap is a taken branch with three extras. One: the trapping instruction itself must not reach memory. FlushM squashes it, the clear your divider already uses.

**[02:59]** Two: the next PC is mtvec. Three: the CSRs are written in the same clock edge.

**[03:06]** And mret is just a jump in execute, to mepc.

## Interrupts pick a victim

**[03:12]** An interrupt belongs to no instruction: it comes from a wire. The hardware must pick one.

**[03:20]** Our rule: the victim is whatever is in execute. Here, a store to the UART.

**[03:27]** Then everything happens as for the ecall, victim squashed too.

**[03:32]** Why squash it? mret returns to this very store. Without FlushM, the UART would send the character twice.

**[03:40]** So mepc gets the victim's own address, no plus four: it has not run yet.

## Bubbles have no PC

**[03:48]** A subtle problem. In the load-use case your hazard unit stalls the add and puts a bubble into execute.

**[03:56]** An interrupt arrives in cycle four. Execute holds that bubble, and FlushE made its PCE zero.

**[04:04]** Take it there, and mret restarts the program from address zero. A bubble cannot be a victim.

**[04:13]** The fix: a valid bit that travels with every instruction.

**[04:17]** Flushes and bubbles clear it. The interrupt waits for a valid instruction: one cycle later, the add is the victim.

**[04:26]** The same bit answers a question from last time: minstret counts ValidW.

Valid bits: `ValidD`, `ValidE`, `ValidM`, `ValidW`, cleared by the same flush/clear as their pipeline register. Interrupts only when `ValidE = 1`; `minstret` counts `ValidW`.

## Priorities: a trap beats a branch and a stall

**[04:34]** A taken branch in execute and an interrupt, in the same cycle. Which wins?

**[04:40]** The trap. mepc gets the branch's address, and after mret it runs again. So the redirect is the last mux before the PC.

**[04:50]** Stalls are sneakier. If the victim is a load with a load-use stall behind it, StallF and StallD freeze the PC and IF/ID registers.

**[05:01]** In your flopenrc, clear sits inside enable: while en is zero, clear does nothing.

**[05:08]** So a stall would block the trap. The rule: a redirect switches the stalls off and the flushes on.

Priority: a trap beats a taken branch (mepc = the branch's PC) and beats a stall. `flopenrc` only clears when `en = 1`, so StallF and StallD must be 0 while a trap or mret redirects the PC.

## The divider

**[05:17]** Your divide sits in execute for thirty-three cycles.

**[05:21]** An interrupt arrives in the middle. Two options.

**[05:25]** Abort: kill the divider and redo the divide later. Fast, but the divider needs a kill input.

**[05:33]** Or wait: no interrupt while execute holds a divide. One more term, divider untouched. Our choice.

**[05:41]** Measured: fifteen cycles late, worst case about thirty-four. Nothing, next to a four thousand cycle UART byte.

## CSR instructions live in EX too

**[05:50]** CSR instructions work in execute too. Safe, because nothing older can still trap.

**[05:56]** The old value goes into ExResultE, so forwarding just works.

**[06:01]** This test forwards into the CSR write and out of the CSR read. Six plus one hundred: the reference run printed hex six A.

## Latency, measured

**[06:13]** Finally, latency. The trap is taken in the very cycle the interrupt line rises.

**[06:20]** Three cycles later the handler's first instruction is in execute.

**[06:24]** A bubble delays it a cycle, a divide up to thirty-four. Compare that with six hundred and ninety-two polling passes.

**[06:34]** A question for paper: an ecall waits in decode, a divide holds execute, a timer interrupt arrives. In what order does each thing happen, and what is mepc each time?

## Recap

**[06:51]** Precise: older instructions finish, the trapping one and younger ones vanish, mepc is exact

**[06:57]** Take every trap in EX: the first stage on the right path, nothing faults later

**[07:04]** A trap is a taken branch plus FlushM, PC = mtvec and the CSR update

**[07:11]** Valid bits: no interrupt on a bubble, and minstret counts ValidW

**[07:16]** A trap beats a branch and a stall; no interrupt while a divide is in EX

**[07:24]** In the next lesson: The hardware plan: modules and signals.
