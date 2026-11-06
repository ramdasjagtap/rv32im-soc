# Lesson 4: Signals that must travel with the instruction

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-4) (length 05:45), or `videos/04_travelling_signals.mp4` after `./render.sh`. Subtitles: `videos/04_travelling_signals.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Where we are
* `00:22` Problem 1: the control signals
* `02:24` Problem 2: the destination register rd
* `03:47` Problem 3: the PC travels too
* `04:19` Naming signals by stage
* `05:10` Recap

## Where we are

**[00:05]** We cut the datapath into five stages with four pipeline registers. But if you build exactly this, it will not work yet. Three kinds of information still use plain wires that skip the registers. Let us find them.

## Problem 1: the control signals

**[00:23]** The control unit sits in decode. It looks at the opcode and produces signals like ALUSrc, ALUControl, MemWrite, RegWrite and ResultSrc.

**[00:32]** But look where these signals are used: ALUSrc and ALUControl in execute, MemWrite in memory, ResultSrc and RegWrite in write back.

**[00:42]** Suppose the load is in decode. The control unit says: memory read, write a register.

**[00:48]** One cycle later, the load is in execute and needs its ALU signals. But the control unit is already decoding the next instruction, the add. Its outputs now describe the add, not the load. The load would be executed with the wrong signals.

**[01:11]** The fix: decode once, in the decode stage, and then let the control signals ride along with their instruction, through the pipeline registers, until the stage that uses them.

**[01:24]** We sort the control signals into three bundles: E for execute, M for memory, and W for write back.

**[01:32]** Clock edge: all three bundles are saved in ID slash EX together with the load. In execute, the E bundle is used by the SrcB mux and the ALU. Its job is done.

**[01:48]** Next edge: M and W move into EX slash MEM. The data memory uses M to decide whether to write.

**[01:57]** Last edge: W arrives in write back, and tells the result mux what to pick and the register file whether to write.

**[02:08]** So the control unit itself does not change at all. We only add flip-flops to carry its outputs along. The bundles get smaller as they go, because each stage takes what it needs.

## Problem 2: the destination register rd

**[02:24]** The second problem is sneaky, and almost everyone gets it wrong the first time. Here is the pipeline in cycle five. The load is in write back, ready to write x1.

**[02:38]** Which register does the register file write? Its write address comes from bits 11 to 7 of the instruction, through this short wire.

**[02:48]** But in the pipeline, that wire comes out of IF slash ID, which holds the instruction in decode: the or. So the load's data would be written into x9 instead of x1. Wrong register! The or just gave the load its own address.

**[03:09]** The fix: carry rd along with the instruction. Bits 11 to 7 go into ID slash EX, then EX slash MEM, then MEM slash WB, and only that last copy, RdW, is used as the write address.

**[03:25]** Now when the load reaches write back, the register file gets both the data and the register number from the same instruction: write x1. Correct!

**[03:36]** The same goes for RegWrite. The write enable and the write address and the write data must all come from the write back stage.

## Problem 3: the PC travels too

**[03:47]** The third one: the branch target adder in execute computes PC plus immediate. Which PC? Not the PC register; that already points two instructions further. It must be the PC of the branch itself, so the PC also travels: PCF, PCD, PCE.

**[04:05]** Likewise, jal and jalr write PC plus 4 into rd in write back. So PC plus 4 travels all the way to the end: PCPlus4D, E, M, W.

## Naming signals by stage

**[04:20]** With so many copies of the same signal, we need a naming rule. Harris and Harris, the book your design follows, adds one letter at the end: F, D, E, M or W, for the stage where that copy lives.

**[04:38]** For example, the instruction is InstrF in fetch and InstrD in decode. The destination register is RdD, RdE, RdM and RdW.

**[04:47]** This gives you a golden rule for debugging: logic in the execute stage may only use signals that end in E. If you see an E signal mixed with a D signal in the same expression, you probably found a bug. The only exceptions are the hazard signals of the next two lessons.

## Recap

**[05:11]** Control signals are decoded once in ID, then ride along in the registers.

**[05:17]** They are grouped by where they are used: E, M and W bundles.

**[05:23]** rd must travel to WB; the register file writes RdW, not Instr[11:7].

**[05:29]** PC travels to EX (branch target), PC + 4 travels to WB (jal/jalr).

**[05:35]** Name every signal by stage: F, D, E, M, W.

**[05:40]** In the next lesson: Data hazards and forwarding.
