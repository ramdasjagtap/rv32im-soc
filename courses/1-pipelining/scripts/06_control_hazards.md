# Lesson 6: Control hazards: branches and jumps

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-6) (length 05:14), or `videos/06_control_hazards.mp4` after `./render.sh`. Subtitles: `videos/06_control_hazards.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` When is the next instruction not PC + 4?
* `01:07` Option 1: always wait
* `01:19` Option 2: predict not taken, flush if wrong
* `02:35` The hardware for flushing
* `03:21` What will it cost on your benchmark?
* `04:28` Better tricks, for later
* `04:44` Recap

## When is the next instruction not PC + 4?

**[00:05]** Fetch always grabs the next instruction at PC plus 4. That is right most of the time, but not after a taken branch or a jump. Then the next instruction lives somewhere else.

**[00:22]** Here is a beq that jumps to label L. Where is the decision made? In execute: the ALU subtracts x1 minus x2 and checks the zero flag, and the branch target adder computes PC plus offset. Both in cycle 3.

**[00:39]** But the fetch stage did not wait. In cycles 2 and 3 it already fetched the add and the sub, the instructions right after the branch.

**[00:51]** If the branch is taken, these two should never have run! In the single-cycle CPU this problem did not exist, because the branch was finished before the next fetch. This is called a control hazard.

## Option 1: always wait

**[01:08]** Simple option: after every branch, stop fetching until we know. That costs two cycles for every branch, taken or not. Too slow.

## Option 2: predict not taken, flush if wrong

**[01:19]** Better option: guess. We guess that the branch is not taken, and keep fetching at PC plus 4 as usual. If the guess is right, we lose nothing at all.

**[01:32]** Not taken: the add and the sub were exactly the right instructions. Perfect.

**[01:39]** Taken: at the end of cycle 3 the branch says: wrong guess, go to L.

**[01:46]** So in cycle 4 we flush the two wrong instructions: we turn them into bubbles by clearing the IF slash ID and ID slash EX registers. They never reach memory or write back, so they cannot do any damage.

**[02:03]** At the same time, the PC is loaded with the branch target, and the correct instruction at L is fetched in cycle 4.

**[02:14]** Cost of a taken branch: two lost cycles. This is called the branch penalty.

**[02:20]** Jumps, jal and jalr, are always taken, so in this simple design they always pay the two cycles as well. jalr is handled the same way, only its target comes from the ALU.

## The hardware for flushing

**[02:37]** In hardware, the branch decision moves to execute. Your controller decides the branch in the same module as decoding; now that small case statement on funct3 and the zero flag must use the execute-stage copies: funct3E and ZeroE. It produces PCSrcE.

**[02:54]** PCSrcE selects PCTargetE as the next PC, through this long wire back to the PC multiplexer.

**[03:02]** And the hazard unit gets two more outputs. FlushD clears IF slash ID, FlushE clears ID slash EX.

**[03:10]** Only three lines of logic. FlushE is also used by the load stall from the last lesson, so the two conditions are OR-ed together.

```verilog
PCSrcE = (BranchE & BranchTakenE) | JumpE;  // decided in Execute
FlushD = PCSrcE;                             // clear IF/ID
FlushE = lwStall | PCSrcE;                   // clear ID/EX
```

## What will it cost on your benchmark?

**[03:22]** Now we can estimate the cost with your own benchmark numbers. This is the instruction mix your benchmark measured over all five programs.

**[03:32]** Jumps are 15 percent of instructions and each costs 2 cycles. Branches are 13.5 percent, about 61 percent of them are taken, and each taken one costs 2. Loads are 16 percent, and some of them are followed by a use, costing 1.

**[03:51]** Together: a CPI of about one and a half. So the pipeline needs about one and a half cycles per instruction instead of one.

**[04:02]** Is that bad? No! Remember the formula: time equals number of instructions, times CPI, times clock period.

**[04:10]** If pipelining makes your clock about three times faster, say 9 nanoseconds instead of 26.4, then even with a CPI of 1.5 the program runs about twice as fast. These are estimates; your make bench run will give the real numbers.

## Better tricks, for later

**[04:29]** Real processors fight this penalty with clever tricks: deciding branches earlier, and branch predictors that remember what each branch did last time. They are great next projects, but first get the simple version working.

## Recap

**[04:45]** Control hazard: we fetch before the branch is decided.

**[04:49]** Predict not taken: keep fetching PC + 4.

**[04:53]** Taken branch or jump: flush IF/ID and ID/EX, load PCTargetE.

**[04:58]** FlushD = PCSrcE, FlushE = lwStall | PCSrcE.

**[05:02]** Estimated CPI about 1.5, but a much faster clock: overall a win.

**[05:08]** In the next lesson: The Verilog recipe, step by step.
