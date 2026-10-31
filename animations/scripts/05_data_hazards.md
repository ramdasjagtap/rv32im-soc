# Lesson 5: Data hazards: forwarding and stalls

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-5) (length 07:55), or `videos/05_data_hazards.mp4` after `./render.sh`. Subtitles: `videos/05_data_hazards.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Instructions that depend on each other
* `01:14` Fix 0: write first, read second
* `02:01` Fix 1: just wait (stall)
* `02:33` Fix 2: forwarding
* `03:33` The forwarding hardware
* `04:32` The forwarding rule
* `05:32` The one case forwarding cannot fix: load-use
* `07:23` Recap

## Instructions that depend on each other

**[00:05]** Real programs are full of instructions that need the result of an earlier instruction. Here, add writes x1, and the next four instructions all read x1.

**[00:19]** When does x1 really get its new value? Only in write back, in cycle 5.

**[00:26]** And when do the others read x1? In decode, when they read the register file: cycles 3, 4, 5 and 6.

**[00:35]** Draw an arrow from where x1 is written to where it is read. The sub and the or read x1 in cycles 3 and 4. That is before cycle 5. Their arrows go backwards in time! They would read the old x1. The xor, in cycle 6, is fine.

**[00:56]** This is called a data hazard: an instruction wants to read a value that an older instruction has not written yet. In the single-cycle CPU it could never happen, because each instruction was completely finished before the next began.

## Fix 0: write first, read second

**[01:15]** Look at the and instruction first. It reads x1 in cycle 5, the very same cycle in which add writes it. Who wins?

**[01:25]** Your register file writes on the rising clock edge, at the end of the cycle. So during cycle 5 the and still reads the old value.

**[01:37]** The trick from Harris and Harris: write on the falling edge instead, in the middle of the cycle. The write happens in the first half, the read sees the new value in the second half.

**[01:52]** In Verilog that is one word in regfile.v: negedge instead of posedge. Now the and is safe.

## Fix 1: just wait (stall)

**[02:01]** For the sub and the or, the simplest fix is to wait: hold them in decode until the add has written x1. Every waiting cycle puts a bubble, an empty slot, into the pipeline. A compiler could also insert nop instructions to do the same.

**[02:21]** It works, but it is slow: two lost cycles after every instruction that produces a value for its neighbour, and that happens all the time.

## Fix 2: forwarding

**[02:34]** Think again. When is x1 actually computed? Not in write back. The ALU computes x2 plus x3 in the execute stage, in cycle 3. Write back only copies it into the register file later.

**[02:49]** In cycle 4, the sub needs x1 at its ALU input. And at that moment the answer is sitting right there, in the EX slash MEM register. So instead of waiting, we build a short-cut wire that sends it straight back to the ALU. This is called forwarding, or bypassing.

**[03:11]** In cycle 5, the or needs x1 at its ALU input. By then the add is in write back and the value is in the MEM slash WB register. A second short-cut sends it back from there.

**[03:27]** Both arrows now point forward in time. No waiting at all!

## The forwarding hardware

**[03:34]** Here is the execute stage, zoomed in. Without forwarding, the ALU inputs come only from the ID slash EX register: the values read from the register file.

**[03:46]** We add a three-input multiplexer in front of each ALU input. Input zero zero: the normal register value.

**[03:54]** Input one zero: ALUResultM, the result of the instruction one step ahead, taken from the EX slash MEM register.

**[04:02]** Input zero one: ResultW, the result of the instruction two steps ahead, coming from the write back stage.

**[04:11]** Who controls these muxes? A new small block called the hazard unit. It produces two select signals, ForwardAE and ForwardBE.

**[04:20]** Example: sub is in execute and add is one step ahead in memory. The hazard unit selects ALUResultM, and the right value flows into the ALU.

## The forwarding rule

**[04:33]** Here is the whole rule for ALU input A, in Verilog. Rs1E is the source register of the instruction in execute.

```verilog
if      ((Rs1E == RdM) && RegWriteM && (Rs1E != 0)) ForwardAE = 2'b10; // from MEM
else if ((Rs1E == RdW) && RegWriteW && (Rs1E != 0)) ForwardAE = 2'b01; // from WB
else                                                ForwardAE = 2'b00; // register file
// ForwardBE: the same, with Rs2E
```

**[04:42]** First condition: the instruction in memory writes the very register we want to read.

**[04:49]** Second: it really writes a register. A store or a branch also has bits in the rd field, but they mean nothing.

**[04:59]** Third: the register is not x0. x0 is always zero, even if some instruction tries to write it.

**[05:08]** Why check memory before write back? If both stages write x1, the one in memory is newer, so its value wins.

**[05:17]** For ALU input B, copy the same rule and use Rs2E. That is the entire forwarding unit. Note that Rs1 and Rs2 must now also travel into the ID slash EX register.

## The one case forwarding cannot fix: load-use

**[05:33]** Forwarding has one weak spot: loads. Here a load writes x1 and the very next instruction uses x1.

**[05:41]** A load gets its value from data memory, so the value exists only at the end of the memory stage, cycle 4. But the add needs it at the start of its execute stage, also cycle 4. We would have to send the data back in time. Impossible.

**[06:02]** The only fix is to wait one cycle. This is called a stall.

**[06:08]** In cycle 4, the add stays in decode, and the or stays in fetch. They simply repeat their stage. A bubble, which does nothing, goes into execute instead.

**[06:21]** One cycle later the load has its data, and normal forwarding from the write back stage delivers it to the add just in time.

**[06:31]** The hazard unit detects it like this: if the instruction in execute is a load, and its destination is a source of the instruction in decode, then stall.

```verilog
lwStall = LoadE && ((Rs1D == RdE) || (Rs2D == RdE)); // LoadE: ResultSrcE == 3'b001
StallF  = lwStall;   // PC register keeps its value
StallD  = lwStall;   // IF/ID register keeps its value
FlushE  = lwStall;   // ID/EX register is cleared -> bubble
```

**[06:44]** Stalling means three things. Turn off the enable of the PC register, so the same instruction is fetched again. Turn off the enable of IF slash ID, so the add stays in decode. And clear ID slash EX to zero. All control signals zero means a bubble: no register write, no memory write.

**[07:07]** In your design, the instruction in execute is a load when ResultSrcE equals zero zero one. A good compiler can often hide this cost by moving an unrelated instruction in between the load and its use.

## Recap

**[07:23]** Data hazard: an instruction reads a register before an older one wrote it.

**[07:29]** Register file writes on the falling edge: same-cycle read is fine.

**[07:35]** Forwarding: send ALUResultM or ResultW straight back to the ALU inputs.

**[07:40]** Hazard unit compares Rs1E/Rs2E with RdM/RdW to set ForwardAE/BE.

**[07:44]** Load-use: stall 1 cycle (StallF, StallD, FlushE), then forward.

**[07:49]** In the next lesson: Control hazards: branches and jumps.
