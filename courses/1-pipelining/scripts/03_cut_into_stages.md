# Lesson 3: Cutting the datapath into stages

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-3) (length 06:53), or `videos/03_cut_into_stages.mp4` after `./render.sh`. Subtitles: `videos/03_cut_into_stages.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Step 1: find the five stages
* `01:01` Step 2: why we cannot just overlap
* `01:52` Step 3: insert pipeline registers
* `03:20` What is stored in each register?
* `04:20` Step 4: watch the pipeline run
* `05:13` What did we gain?
* `06:21` Recap

## Step 1: find the five stages

**[00:05]** Here is your single-cycle datapath again. Our first job is only to look at it and decide which part belongs to which stage. We do not change anything yet.

**[00:18]** Fetch owns the PC, the PC multiplexer, the instruction memory and the plus-4 adder.

**[00:25]** Decode owns the control unit, the register file read ports, and the extend unit.

**[00:31]** Execute owns the SrcB multiplexer, the ALU and the branch-target adder.

**[00:37]** Memory owns the data memory.

**[00:39]** Write back owns the result multiplexer, and the wire that goes back to the register file to write the destination register.

**[00:49]** One special case: the register file is drawn in decode, but it is used twice. Decode reads it, and write back writes it. Remember that; it will matter later.

## Step 2: why we cannot just overlap

**[01:02]** Now, the naive idea: just start a new instruction every 200 picoseconds, without changing any hardware. What goes wrong?

**[01:11]** Say the add is in the ALU. Its numbers came from the register file through plain wires.

**[01:18]** Now we fetch the next instruction, a subtract. The instruction memory output changes immediately.

**[01:25]** A wire holds only one value at a time. The subtract's register numbers rush through the register file and change the ALU inputs while the add is still being computed. The add gets the wrong numbers. Everything mixes up.

**[01:43]** We need something that holds each instruction's values steady while the next instruction moves in behind it.

## Step 3: insert pipeline registers

**[01:52]** That something is a register: a row of flip-flops, exactly like your PC register, just much wider. A register changes its output only at the rising edge of the clock. Between edges it holds its value perfectly still.

**[02:09]** Between every two stages we place one. This one is called IF slash ID.

**[02:15]** Between every two stages we place one. This one is called ID slash EX.

**[02:22]** Between every two stages we place one. This one is called EX slash MEM.

**[02:28]** Between every two stages we place one. This one is called MEM slash WB.

**[02:35]** Now every wire that crosses from one stage to the next goes through a register. Each stage works only on what is stored in the register on its left, and puts its answer into the register on its right.

**[02:52]** Think of trays between workers on an assembly line. A worker takes the part from the tray in front of them, works on it, and puts it in the next tray. When the bell rings, which is the clock edge, all trays move forward at once.

**[03:12]** And notice: the PC register you already have is really the first pipeline register. It feeds the fetch stage.

## What is stored in each register?

**[03:22]** Each register must store everything that the later stages will still need, because the earlier stage will be busy with a different instruction next cycle.

**[03:33]** IF slash ID holds the fetched instruction and its PC.

**[03:38]** ID slash EX holds the two register values, the immediate, the PC, the register numbers, and the control signals for the later stages.

**[03:48]** EX slash MEM holds the ALU result, the data to store, the destination register number, and the remaining control signals.

**[03:57]** MEM slash WB holds the value read from memory, the ALU result, the destination register number and the write-back control signals.

**[04:07]** Do not worry about memorising this list. In the next lesson we will see why each of these must travel along, especially the destination register and the control signals.

## Step 4: watch the pipeline run

**[04:21]** Let us run five instructions that do not depend on each other. Each coloured tag shows which instruction is inside a stage. Watch what happens at every clock edge.

**[04:34]** Clock edge one: the load is fetched.

**[04:37]** Edge two: the load moves into decode, its values were caught by IF slash ID. The add is fetched behind it.

**[04:47]** Edge three: three instructions are inside the CPU at once.

**[04:52]** Edge four: four.

**[04:54]** Edge five: every stage is busy. Five instructions, five stages, one clock cycle each.

**[05:00]** Edge six: the load has written its result and leaves. One instruction finishes every cycle.

## What did we gain?

**[05:14]** What did we gain? Before, one clock period had to fit the whole path through all five stages. Now it only has to fit the slowest single stage.

**[05:26]** Your own Quartus report splits the critical path into parts. Without the wires, the instruction memory took about 3.2 nanoseconds, the register file 1, the mux and ALU about 2.9, the data memory 2.2, and the write back about 1.

**[05:44]** In the single-cycle CPU, all of these add up in one clock period, plus all the wire delay between them. After pipelining, each clock period holds only one of them. You can realistically expect the maximum clock frequency to go up two to four times. You will measure the real number with make bench.

**[06:07]** The price is a little extra hardware: about 400 more flip-flops for the four registers, and a few cycles lost to hazards, which we will fix in lessons 5 and 6.

## Recap

**[06:22]** Mark which hardware belongs to IF, ID, EX, MEM and WB.

**[06:27]** Without registers, a new instruction would overwrite the old one's signals.

**[06:32]** Insert 4 pipeline registers: IF/ID, ID/EX, EX/MEM, MEM/WB.

**[06:36]** Each register stores everything later stages still need.

**[06:40]** At every clock edge, every instruction moves one stage to the right.

**[06:46]** In the next lesson: Signals that must travel with the instruction.
