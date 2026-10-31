# Lesson 7: The Verilog recipe, step by step

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-7) (length 09:48), or `videos/07_verilog_recipe.mp4` after `./render.sh`. Subtitles: `videos/07_verilog_recipe.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Before you start
* `00:42` Step 1: new register types
* `01:20` Step 1: new register types (continued)
* `01:44` Step 2: Fetch and the IF/ID register
* `02:36` Step 3: Decode
* `03:14` Step 4: the ID/EX register
* `03:57` Step 5: Execute with forwarding
* `04:34` Step 6: EX/MEM and Memory
* `05:23` Step 7: MEM/WB and Write back
* `05:46` Step 8: the hazard unit
* `06:21` Step 9: controller and top level
* `07:17` Step 10: test it
* `09:08` Recap

## Before you start

**[00:05]** This last lesson turns everything into Verilog, file by file. The code is also in the reading script, so you can copy it.

**[00:16]** First, make a git branch, so your working single-cycle CPU stays safe on main. You will add five small files and change four. Then the testbench needs a few changes, because it was written for one instruction per cycle.

**[00:33]** Work in the order of this lesson, and run the simulator often. Small steps make bugs easy to find.

## Step 1: new register types

```verilog
// NEW FILE code/flopenr.v : register with enable (PC)
module flopenr #(parameter WIDTH = 32)(
  input  wire             clk, reset, en,
  input  wire [WIDTH-1:0] d,
  output reg  [WIDTH-1:0] q);
  always @(posedge clk or posedge reset)
    if (reset)   q <= 0;
    else if (en) q <= d;          // en = 0 : keep old value (stall)
endmodule
// NEW FILE code/flopenrc.v : enable + clear (IF/ID)
module flopenrc #(parameter WIDTH = 32)(
  input  wire             clk, reset, en, clear,
  input  wire [WIDTH-1:0] d,
  output reg  [WIDTH-1:0] q);
  always @(posedge clk or posedge reset)
    if (reset)   q <= 0;
    else if (en) q <= clear ? 0 : d;   // clear : bubble (flush)
endmodule
```

**[00:42]** Step one: we need registers that can stall and flush. Here are the first two.

**[00:49]** Your flopr always loads d at the clock edge. For stalls we need a register that can refuse: flopenr has an enable. When en is zero it keeps its old value. We use it for the PC.

**[01:06]** flopenrc has an enable and a clear. Clear loads zero, which turns the stored instruction into a bubble. We use it for IF slash ID, which must both stall and flush.

## Step 1: new register types (continued)

```verilog
// NEW FILE code/floprc.v : clear only (ID/EX)
module floprc #(parameter WIDTH = 32)(
  input  wire             clk, reset, clear,
  input  wire [WIDTH-1:0] d,
  output reg  [WIDTH-1:0] q);
  always @(posedge clk or posedge reset)
    if (reset) q <= 0;
    else       q <= clear ? 0 : d;
endmodule
// NEW FILE code/mux3.v : 3-input mux (forwarding)
module mux3 #(parameter WIDTH = 32)(
  input  wire [WIDTH-1:0] d0, d1, d2,
  input  wire [1:0]       s,
  output wire [WIDTH-1:0] y);
  assign y = s[1] ? d2 : (s[0] ? d1 : d0);
endmodule
```

**[01:21]** Two more small helpers.

**[01:23]** floprc only has a clear. That is ID slash EX: it never stalls, but it is cleared for a bubble.

**[01:32]** And mux3, a three-input multiplexer for the forwarding paths. EX slash MEM and MEM slash WB need nothing new: your existing flopr is enough.

## Step 2: Fetch and the IF/ID register

```verilog
// ===== Fetch =====
mux2 #(32) pcmux(.d0(PCPlus4F), .d1(PCTargetE), .s(PCSrcE), .y(PCBranchF));
assign PCNextF = JalrE ? {ALUResultE[31:1], 1'b0} : PCBranchF;
flopenr #(32) pcreg(.clk(clk), .reset(reset), .en(~StallF),
                    .d(PCNextF), .q(PCF));
adder pcadd4(.a(PCF), .b(32'd4), .y(PCPlus4F));
// PCF goes out to imem, InstrF comes back in
// ===== IF/ID register =====
flopenrc #(96) regD(.clk(clk), .reset(reset), .en(~StallD), .clear(FlushD),
                    .d({InstrF, PCF, PCPlus4F}),
                    .q({InstrD, PCD, PCPlus4D}));
```

**[01:44]** Step two: the fetch stage. Open datapath.v and start at the top.

**[01:50]** Fetch looks almost like before, but every name has a stage letter. The branch target is now PCTargetE and the select is PCSrcE, because branches are decided in execute.

**[02:03]** The PC register becomes a flopenr, enabled by not StallF. During a load stall it keeps its value.

**[02:11]** And here is our first pipeline register. 96 bits: the instruction, its PC, and PC plus 4. Not StallD freezes it, FlushD clears it.

**[02:22]** Notice the trick: we glue the signals together with curly braces on the input side, and split them the same way on the output side. One register, many signals.

## Step 3: Decode

```verilog
// ===== Decode =====
assign Rs1D = InstrD[19:15];
assign Rs2D = InstrD[24:20];
assign RdD  = InstrD[11:7];
regfile rf(.clk(clk), .wr_en(RegWriteW),              // W signals!
           .rd_addr1(Rs1D), .rd_addr2(Rs2D),
           .wr_addr(RdW),   .wr_data(ResultW),
           .rd_data1(RD1D), .rd_data2(RD2D));
extend ext(.instr(InstrD[31:7]), .immsrc(ImmSrcD), .immext(ImmExtD));
// and inside regfile.v:   always @(negedge clk)   // was posedge
```

**[02:36]** Step three: decode.

**[02:38]** Decode takes its fields from InstrD, the instruction stored in IF slash ID.

**[02:44]** The register file is read in decode, but written from write back. So the write enable, write address and write data are RegWriteW, RdW and ResultW. This is the bug from lesson four. Get it right here.

**[03:00]** And change one word in regfile.v: write on the negative clock edge, so a value written in write back can be read in decode in the same cycle.

## Step 4: the ID/EX register

```verilog
// ===== ID/EX register: data (5 x 32 + 3 x 5 = 175 bits) =====
floprc #(175) regE(.clk(clk), .reset(reset), .clear(FlushE),
  .d({RD1D, RD2D, PCD, ImmExtD, PCPlus4D, Rs1D, Rs2D, RdD}),
  .q({RD1E, RD2E, PCE, ImmExtE, PCPlus4E, Rs1E, Rs2E, RdE}));
// ===== ID/EX register: control (16 bits) =====
floprc #(16) ctrlE(.clk(clk), .reset(reset), .clear(FlushE),
  .d({RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD,
      ALUControlD, ALUSrcD, JalrD, funct3D}),
  .q({RegWriteE, ResultSrcE, MemWriteE, JumpE, BranchE,
      ALUControlE, ALUSrcE, JalrE, funct3E}));
```

**[03:14]** Step four: the ID slash EX register. Count your bits carefully; a wrong width is a classic bug.

**[03:22]** ID slash EX is the widest register. The two register values, PC, immediate, PC plus 4, and the three register numbers, which the hazard unit needs.

**[03:34]** The control signals travel in their own register. It is cleared by FlushE too, so a bubble has RegWrite and MemWrite equal to zero and does nothing.

**[03:46]** funct3 travels as well, because the branch decision in execute needs it, and so does the data memory for byte and halfword access.

## Step 5: Execute with forwarding

```verilog
// ===== Execute =====
mux3 #(32) famux(.d0(RD1E), .d1(ResultW), .d2(FwdM), .s(ForwardAE), .y(SrcAE));
mux3 #(32) fbmux(.d0(RD2E), .d1(ResultW), .d2(FwdM), .s(ForwardBE), .y(WriteDataE));
mux2 #(32) srcbmux(.d0(WriteDataE), .d1(ImmExtE), .s(ALUSrcE), .y(SrcBE));
alu   alu_inst(.a(SrcAE), .b(SrcBE), .alucontrol(ALUControlE),
               .alu_out(ALUResultE), .zero(ZeroE));
adder pctargetadd(.a(PCE), .b(ImmExtE), .y(PCTargetE));
// branch decision: MOVED here from controller.v
always @(*) case (funct3E)
  3'b000, 3'b101, 3'b111: BranchTakenE =  ZeroE;   // beq  bge  bgeu
  3'b001, 3'b100, 3'b110: BranchTakenE = ~ZeroE;   // bne  blt  bltu
  default:                BranchTakenE = 1'b0;
endcase
assign PCSrcE = (BranchE & BranchTakenE) | JumpE;
```

**[03:58]** Step five: execute. This is where forwarding happens.

**[04:02]** Two forwarding muxes in front of the ALU, controlled by ForwardAE and ForwardBE from the hazard unit.

**[04:10]** Careful: the store data is the output of the B forwarding mux, WriteDataE, not RD2E. A store needs the forwarded value too.

**[04:19]** The small branch case statement moves out of the controller into execute, and uses funct3E and ZeroE.

**[04:27]** And PCSrcE goes back to fetch and to the hazard unit.

## Step 6: EX/MEM and Memory

```verilog
// ===== EX/MEM register =====
flopr #(165) regM(.clk(clk), .reset(reset),
  .d({ALUResultE, WriteDataE, PCPlus4E, ImmExtE, PCTargetE, RdE}),
  .q({ALUResultM, WriteDataM, PCPlus4M, ImmExtM, PCTargetM, RdM}));
flopr #(8) ctrlM(.clk(clk), .reset(reset),
  .d({RegWriteE, ResultSrcE, MemWriteE, funct3E}),
  .q({RegWriteM, ResultSrcM, MemWriteM, funct3M}));
// ===== Memory =====  dmem (outside the core) now gets:
//   addr = ALUResultM, wr_data = WriteDataM, wr_en = MemWriteM, funct3 = funct3M
// value to forward from MEM (lui/auipc/jal results are NOT in ALUResultM)
assign FwdM = (ResultSrcM == 3'b010) ? PCPlus4M  :
              (ResultSrcM == 3'b011) ? ImmExtM   :
              (ResultSrcM == 3'b100) ? PCTargetM : ALUResultM;
```

**[04:34]** Step six: the memory stage.

**[04:37]** EX slash MEM uses your plain flopr. It carries everything write back may still need: ALU result, store data, PC plus 4, immediate and branch target, and RdM.

**[04:49]** The data memory now gets the M-stage signals. Do not forget funct3M: your testbench currently wires dmem to Instr bits 14 to 12, which would now be a different instruction!

**[05:02]** A special point for YOUR design. lui, auipc and jal do not put their result in the ALU result; your result mux picks the immediate, PC target or PC plus 4. So we forward FwdM, the value this instruction will really write, instead of just ALUResultM.

## Step 7: MEM/WB and Write back

```verilog
// ===== MEM/WB register =====
flopr #(165) regW(.clk(clk), .reset(reset),
  .d({ALUResultM, ReadDataM, PCPlus4M, ImmExtM, PCTargetM, RdM}),
  .q({ALUResultW, ReadDataW, PCPlus4W, ImmExtW, PCTargetW, RdW}));
flopr #(4) ctrlW(.clk(clk), .reset(reset),
  .d({RegWriteM, ResultSrcM}), .q({RegWriteW, ResultSrcW}));
// ===== Write back =====
assign ResultW = (ResultSrcW == 3'b000) ? ALUResultW :
                 (ResultSrcW == 3'b001) ? ReadDataW  :
                 (ResultSrcW == 3'b010) ? PCPlus4W   :
                 (ResultSrcW == 3'b011) ? ImmExtW    :
                 (ResultSrcW == 3'b100) ? PCTargetW  : 32'bx;
```

**[05:24]** Step seven: write back, the last stage.

**[05:27]** MEM slash WB is the same shape: now with the read data instead of the store data.

**[05:35]** And the result mux is your old one, just with W signals. ResultW goes to the register file and to the forwarding muxes.

## Step 8: the hazard unit

```verilog
// NEW FILE code/hazard.v
module hazard(
  input  wire [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
  input  wire       PCSrcE, LoadE, RegWriteM, RegWriteW,
  output reg  [1:0] ForwardAE, ForwardBE,
  output wire       StallF, StallD, FlushD, FlushE);
  always @(*) begin                                     // forwarding
    if      ((Rs1E == RdM) && RegWriteM && (Rs1E != 0)) ForwardAE = 2'b10;
    else if ((Rs1E == RdW) && RegWriteW && (Rs1E != 0)) ForwardAE = 2'b01;
    else                                                ForwardAE = 2'b00;
    if      ((Rs2E == RdM) && RegWriteM && (Rs2E != 0)) ForwardBE = 2'b10;
    else if ((Rs2E == RdW) && RegWriteW && (Rs2E != 0)) ForwardBE = 2'b01;
    else                                                ForwardBE = 2'b00;
  end
  wire lwStall = LoadE && ((Rs1D == RdE) || (Rs2D == RdE));   // load-use
  assign StallF = lwStall;
  assign StallD = lwStall;
  assign FlushD = PCSrcE;                                      // branch/jump
  assign FlushE = lwStall || PCSrcE;
endmodule
// in datapath.v:  LoadE = (ResultSrcE == 3'b001);
```

**[05:47]** Step eight: the hazard unit. You have seen every line of it already.

**[05:53]** The hazard unit is one new module. Its inputs are register numbers and a few control signals from different stages. This is the only place where mixing stage letters is allowed.

**[06:07]** The forwarding rule from lesson five, once for each ALU input.

**[06:12]** The load-use stall from lesson five.

**[06:15]** And the flushes for branches and jumps from lesson six.

## Step 9: controller and top level

```verilog
// controller.v : decode only, works on InstrD
//   op = InstrD[6:0], funct3 = InstrD[14:12], funct7b5 = InstrD[30]
//   outputs: RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD,
//            ALUControlD, ALUSrcD, ImmSrcD, JalrD
//   REMOVE: the zero input, BranchTaken, PCSrc  (now in Execute)
// maindec.v : replace EVERY x (3'bxxx, 2'bxx, 1'bx) with 0 !
//   an x in ResultSrcE makes LoadE = x -> stall = x -> PC = xxxxxxxx
// riscv.v : the ports now come from the right stages
//   PC        -> PCF            Instr     -> InstrF
//   ALUResult -> ALUResultM     WriteData -> WriteDataM
//   MemWrite  -> MemWriteM      ReadData  -> ReadDataM
//   NEW output funct3M  (tb.v used Instr[14:12] for dmem!)
```

**[06:22]** Step nine: the controller and the top level.

**[06:26]** The controller keeps the main decoder and the ALU decoder, and gets its inputs from InstrD.

**[06:33]** Remove the zero input and the branch logic; they now live in execute.

**[06:39]** One more thing that will bite you in simulation. maindec uses x, don't care, for signals an instruction does not need. In the single-cycle CPU that was harmless. But the hazard unit looks at ResultSrcE of every instruction. An x there makes the stall signal x, and then the PC becomes x x x. So replace every x in maindec with zero.

**[07:06]** In riscv.v, the ports to the memories now come from the right stages: PCF and InstrF for instruction memory, M-stage signals for data memory.

## Step 10: test it

**[07:18]** Step ten: testing. Your testbench was written for a single-cycle CPU, so it needs a few changes.

**[07:26]** The halt detection waits for the PC to stop changing at j dot. In the pipeline the PC keeps moving past it and jumping back, so detect a jump to itself in execute instead. But skip jalr: a ret also has offset zero, and it is not a halt!

**[07:47]** Then write a tiny test program for every hazard we discussed: back-to-back use, use after one instruction, load followed by use, taken and not-taken branches, jal and jalr, lui followed by use, and a store right after an add.

**[08:04]** The best check of all: the final registers and memory must be exactly the same as on your single-cycle CPU. Same program, same answers, only the timing changes.

**[08:16]** Finally, run make bench. You should see CPI go above one and Fmax go up. Compare the execution time with the single-cycle numbers. That is your result!

**[08:28]** And here is some encouragement. The exact code from this lesson was assembled and simulated next to your single-cycle CPU on your five benchmark programs. Every register and every memory word came out identical, and the pipeline needed about 1.54 cycles per instruction, very close to our estimate of 1.5 from lesson six.

**[08:51]** If you get stuck, that complete working version is in the animations slash solution folder, with a check script that compares it against your single-cycle CPU. But try it yourself first. That is where the learning happens.

## Recap

**[09:08]** New blocks: flopenr, flopenrc, floprc, mux3, hazard.

**[09:12]** Datapath split into F, D, E, M, W sections with 4 pipeline registers.

**[09:18]** Register file: write from WB (RegWriteW, RdW, ResultW) on negedge.

**[09:23]** Branch decision moves to Execute; FwdM handles lui/auipc/jal forwarding.

**[09:27]** maindec: no x values. Halt check: PCSrcE && !JalrE && PCTargetE == PCE.

**[09:34]** Test every hazard and compare against the single-cycle CPU.

**[09:39]** That is the whole journey, from a single-cycle CPU to a pipelined one. Go build it, and have fun!
