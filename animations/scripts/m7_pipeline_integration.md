# Lesson 7: M in your pipeline: modules and signals

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-7) (length 07:40), or `videos/m7_pipeline_integration.mp4` after `./render.sh`. Subtitles: `videos/m7_pipeline_integration.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Which stage?
* `00:30` Decode: one new control bit
* `01:00` ID/EX: carry it to execute
* `01:27` Execute: a unit next to the ALU
* `02:25` Forwarding works unchanged
* `03:00` The divider holds execute
* `03:45` The hazard unit: two new outputs
* `04:36` Registers that need new ports
* `05:11` The divider handshake
* `06:06` All the new signals
* `06:28` Cases to think through
* `07:04` Recap

## Which stage?

**[00:05]** Where in your pipeline should multiply and divide happen? Think about what they need and what they produce.

**[00:14]** They need two register values, exactly like add. Those are ready in execute, after the forwarding muxes. They produce a result for rd, exactly like add. So they belong in execute, right next to the ALU.

## Decode: one new control bit

```verilog
// controller.v
input  wire [6:0] funct7,   // InstrD[31:25]
output wire       MulDiv,
assign MulDiv = (op == 7'b0110011) && (funct7 == 7'b0000001);
```

**[00:31]** Start in decode. Your controller only receives bit five of funct7 today. It needs all seven bits, so that it can recognise funct7 equals 0000001.

**[00:42]** Then one comparison makes the new control bit. Call it MulDiv: one for any of the eight M instructions. Everything else the main decoder already does for R-type stays the same: RegWrite is one, ALUSrc is zero, ResultSrc picks the ALU result.

## ID/EX: carry it to execute

**[01:01]** The bit is needed in execute, so it travels through the ID/EX register with the other control signals. Your regE_ctrl is sixteen bits wide. It becomes seventeen.

**[01:13]** Good news: funct3 already travels to execute, because your branch unit needs it. So funct3E will select which of the eight operations to do. No other new signal is needed in decode.

## Execute: a unit next to the ALU

**[01:28]** Now the heart of it, the execute stage. The two forwarding muxes deliver rs1 and rs2: SrcA and WriteDataE. Today they feed only the ALU.

**[01:39]** Add the multiplier and the divider next to the ALU, fed by the same two values. Use WriteDataE, the forwarded rs2, not SrcB, which can be an immediate. funct3E tells both units which operation to do.

**[01:55]** A new mux after them picks the result. If MulDivE is zero, the ALU result as before. If it is one, funct3E bit two tells multiply from divide: zero means a mul, one means div or rem.

**[02:11]** The chosen value, call it ExResultE, goes into the EX/MEM register in the place where ALUResultE goes today. From there on, the pipeline cannot tell a multiply from an add.

## Forwarding works unchanged

**[02:25]** What about hazards? Take a multiply, and an add that needs its result right away.

**[02:32]** In cycle four the add is in execute and the mul is in memory. Its product sits in the EX/MEM register, in the slot where an ALU result would be. Your hazard unit already forwards from there. Nothing to change.

**[02:49]** So a one-cycle multiply is free: one new control bit, one new unit, one new mux. The divider is the hard part.

## The divider holds execute

**[03:00]** Now a divide. Its result needs many cycles, so the divide has to stay in execute until the divider is done. Here I drew a five-cycle divider so that the chart fits on the screen.

**[03:16]** Everything behind it must wait too. The add stays in decode, and the or stays in fetch, exactly like a load-use stall, only longer.

**[03:26]** And the stage after execute must not see a half-finished divide. While the divide waits, a bubble, a do-nothing, goes into memory every cycle. When the divider is done, the divide moves on, and the add gets the quotient through normal forwarding.

## The hazard unit: two new outputs

Hazard unit with the divider stall:

```
divStall = DivE & ~DivDone
StallF   = lwStall | divStall
StallD   = lwStall | divStall
StallE   = divStall                (new)
FlushM   = divStall                (new)
FlushE   = lwStall | PCSrcE        (unchanged)
```

`DivE` = MulDivE & funct3E[2] (a div/divu/rem/remu is in EX).

**[03:46]** In the hazard unit this becomes a handful of equations. divStall is one while a divide is in execute and the divider is not done yet. DivE means MulDivE and funct3E bit two.

**[04:00]** While divStall is one, fetch and decode freeze. You already have StallF and StallD for loads: just OR the divider in.

**[04:10]** Two outputs are new. StallE freezes the ID/EX register, so the divide stays in execute. FlushM clears the EX/MEM register, which is the bubble.

**[04:20]** FlushE needs no change. A load-use stall cannot happen while a divide sits in execute, because the instruction in execute is not a load. And PCSrcE is zero, because it is not a branch either.

## Registers that need new ports

**[04:37]** Those two new signals need somewhere to go. Your ID/EX registers are floprc today: they can clear, but not hold. They need an enable, driven by not StallE.

**[04:49]** Your EX/MEM registers are plain flopr today: they cannot clear. They need a clear input, driven by FlushM.

**[04:57]** You already have both kinds of flip-flop. flopenrc, with enable and clear, is your IF/ID register. floprc is your ID/EX register. It is mostly a matter of swapping module names.

## The divider handshake

**[05:11]** How does the divider talk to the pipeline? With a small handshake, the same idea as the state machine from lesson three.

**[05:21]** When a divide reaches execute, DivE goes high. In that first cycle the divider sees start, copies its operands, and becomes busy.

**[05:31]** After the last step, DivDone is high for exactly one cycle, with the result. divStall is DivE and not DivDone, so the stall ends right in that cycle, and the divide moves on to memory.

**[05:46]** One trap. The operands are valid in the first cycle only. If an operand was forwarded from the memory stage, that instruction leaves the pipeline while the divide waits. So the divider must copy both operands into its own registers when start comes.

## All the new signals

| signal | width | from | to |
|---|---|---|---|
| funct7 | 7 | InstrD[31:25] | controller |
| MulDivD / MulDivE | 1 | controller | regE_ctrl → EX mux |
| funct3E | 3 | regE_ctrl (exists) | multiplier, divider, mux |
| MulResE, DivResE | 32 | the two units | result mux |
| ExResultE | 32 | result mux | regM (replaces ALUResultE) |
| DivE, DivDone | 1 | EX | hazard unit |
| StallE | 1 | hazard unit | regE, regE_ctrl enable |
| FlushM | 1 | hazard unit | regM, regM_ctrl clear |

**[06:06]** Here is every new signal in one table, with where it comes from and where it goes. Keep this next to you while you write the RTL.

**[06:18]** Notice what is not in the table: nothing in fetch, nothing in memory, nothing in write back, and no change to forwarding.

## Cases to think through

**[06:29]** Before you write any code, think these cases through on paper, cycle by cycle, with the chart from before. Each one tests a different corner of the stall logic.

**[06:42]** Two divides back to back is a good example. The second one arrives in execute in the cycle after the first leaves. DivDone must be low again by then, or the second divide would not start.

**[06:57]** The test programs in the next lesson contain every one of these cases.

## Recap

**[07:05]** M lives in EX, next to the ALU, fed by SrcA and WriteDataE.

**[07:11]** Decode: MulDiv = (op == 0110011) && (funct7 == 0000001); carry it in regE_ctrl.

**[07:17]** A result mux picks ALU, multiplier or divider; forwarding is unchanged.

**[07:22]** Divider: divStall = DivE & ~DivDone; new StallE and FlushM.

**[07:27]** ID/EX gets an enable, EX/MEM gets a clear; copy the operands at start.

**[07:33]** In the next lesson: Verilog patterns, testing, and your steps.
