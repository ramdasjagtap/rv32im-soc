"""Lesson 7 - The Verilog recipe: converting code/ step by step."""

from common import *

S_BLOCKS1 = """// NEW FILE code/flopenr.v : register with enable (PC)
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
endmodule"""

S_BLOCKS2 = """// NEW FILE code/floprc.v : clear only (ID/EX)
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
endmodule"""

S_FETCH = """// ===== Fetch =====
mux2 #(32) pcmux(.d0(PCPlus4F), .d1(PCTargetE), .s(PCSrcE), .y(PCBranchF));
assign PCNextF = JalrE ? {ALUResultE[31:1], 1'b0} : PCBranchF;
flopenr #(32) pcreg(.clk(clk), .reset(reset), .en(~StallF),
                    .d(PCNextF), .q(PCF));
adder pcadd4(.a(PCF), .b(32'd4), .y(PCPlus4F));
// PCF goes out to imem, InstrF comes back in
// ===== IF/ID register =====
flopenrc #(96) regD(.clk(clk), .reset(reset), .en(~StallD), .clear(FlushD),
                    .d({InstrF, PCF, PCPlus4F}),
                    .q({InstrD, PCD, PCPlus4D}));"""

S_DECODE = """// ===== Decode =====
assign Rs1D = InstrD[19:15];
assign Rs2D = InstrD[24:20];
assign RdD  = InstrD[11:7];
regfile rf(.clk(clk), .wr_en(RegWriteW),              // W signals!
           .rd_addr1(Rs1D), .rd_addr2(Rs2D),
           .wr_addr(RdW),   .wr_data(ResultW),
           .rd_data1(RD1D), .rd_data2(RD2D));
extend ext(.instr(InstrD[31:7]), .immsrc(ImmSrcD), .immext(ImmExtD));
// and inside regfile.v:   always @(negedge clk)   // was posedge"""

S_IDEX = """// ===== ID/EX register: data (5 x 32 + 3 x 5 = 175 bits) =====
floprc #(175) regE(.clk(clk), .reset(reset), .clear(FlushE),
  .d({RD1D, RD2D, PCD, ImmExtD, PCPlus4D, Rs1D, Rs2D, RdD}),
  .q({RD1E, RD2E, PCE, ImmExtE, PCPlus4E, Rs1E, Rs2E, RdE}));
// ===== ID/EX register: control (16 bits) =====
floprc #(16) ctrlE(.clk(clk), .reset(reset), .clear(FlushE),
  .d({RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD,
      ALUControlD, ALUSrcD, JalrD, funct3D}),
  .q({RegWriteE, ResultSrcE, MemWriteE, JumpE, BranchE,
      ALUControlE, ALUSrcE, JalrE, funct3E}));"""

S_EXEC = """// ===== Execute =====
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
assign PCSrcE = (BranchE & BranchTakenE) | JumpE;"""

S_MEM = """// ===== EX/MEM register =====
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
              (ResultSrcM == 3'b100) ? PCTargetM : ALUResultM;"""

S_WB = """// ===== MEM/WB register =====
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
                 (ResultSrcW == 3'b100) ? PCTargetW  : 32'bx;"""

S_HAZ = """// NEW FILE code/hazard.v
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
// in datapath.v:  LoadE = (ResultSrcE == 3'b001);"""

S_CTRL = """// controller.v : decode only, works on InstrD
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
//   NEW output funct3M  (tb.v used Instr[14:12] for dmem!)"""


class L7_VerilogRecipe(Lesson):
    lesson_id = "07"
    lesson_title = "The Verilog recipe, step by step"
    video_name = "07_verilog_recipe"

    def card(self, src, size=17):
        c = Code(code_string=src, language="verilog", formatter_style="one-dark",
                 background="rectangle", add_line_numbers=False,
                 paragraph_config={"font": MONO, "font_size": size},
                 background_config={"fill_color": "#0b0f14", "stroke_color": "#2a3140",
                                    "buff": 0.22})
        c.scale(min(13.4 / c.width, 6.2 / c.height, 1.6))
        c.next_to(self._title_mob, DOWN, buff=0.3)
        c.src_lines = src.split("\n")
        return c

    def line(self, c, key):
        for i, l in enumerate(c.src_lines):
            if key in l:
                return c.code_lines[i]
        raise KeyError(key)

    def mark(self, c, *keys, color=ACCENT):
        return SurroundingRectangle(VGroup(*[self.line(c, k) for k in keys]), color=color,
                                    buff=0.05, stroke_width=3)

    def step(self, title, src, talk, size=17, intro=None):
        self.chapter(title)
        c = self.card(src, size)
        self.note("```verilog\n" + src + "\n```")
        self.say(intro or "Here is the code.", FadeIn(c, shift=UP * 0.2))
        box = None
        for keys, text in talk:
            if keys:
                nb = self.mark(c, *keys)
                anim = [ReplacementTransform(box, nb)] if box else [Create(nb)]
                self.say(text, *anim, run_time=0.6)
                box = nb
            else:
                self.say(text)
        self.play(FadeOut(c), *([FadeOut(box)] if box else []))

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Before you start")
        plan = bullet_list([
            "git checkout -b pipeline      (keep the single-cycle CPU safe on main)",
            "add:     flopenr.v  flopenrc.v  floprc.v  mux3.v  hazard.v",
            "change:  regfile.v  controller.v  datapath.v  riscv.v",
            "then:    .test/tb.v  (it assumes 1 instruction = 1 cycle)",
        ], size=22).shift(UP * 0.4)
        self.say("This last lesson turns everything into Verilog, file by file. The code is also "
                 "in the reading script, so you can copy it.")
        self.say("First, make a git branch, so your working single-cycle CPU stays safe on main. "
                 "You will add five small files and change four. Then the testbench needs a few "
                 "changes, because it was written for one instruction per cycle.",
                 LaggedStart(*[FadeIn(p, shift=RIGHT * 0.2) for p in plan], lag_ratio=0.4), run_time=2.5)
        tip = T("Work in this order and simulate after every step that compiles.", size=24,
                color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("Work in the order of this lesson, and run the simulator often. Small steps make "
                 "bugs easy to find.", FadeIn(tip))
        self.clear_all(keep_title=True)

        # ------------------------------------------------------------------
        self.step("Step 1: new register types", S_BLOCKS1, [
            (["module flopenr"], "Your flopr always loads d at the clock edge. For stalls we need a "
                                 "register that can refuse: flopenr has an enable. When en is zero it "
                                 "keeps its old value. We use it for the PC."),
            (["else if (en) q <= clear"], "flopenrc has an enable and a clear. Clear loads zero, which "
                                          "turns the stored instruction into a bubble. We use it for "
                                          "IF slash ID, which must both stall and flush."),
        ], intro="Step one: we need registers that can stall and flush. Here are the first two.")
        self.step("Step 1: new register types (continued)", S_BLOCKS2, [
            (["module floprc"], "floprc only has a clear. That is ID slash EX: it never stalls, but "
                                "it is cleared for a bubble."),
            (["module mux3"], "And mux3, a three-input multiplexer for the forwarding paths. EX slash "
                              "MEM and MEM slash WB need nothing new: your existing flopr is enough."),
        ], intro="Two more small helpers.")

        # ------------------------------------------------------------------
        self.step("Step 2: Fetch and the IF/ID register", S_FETCH, [
            (["pcmux"], "Fetch looks almost like before, but every name has a stage letter. The "
                        "branch target is now PCTargetE and the select is PCSrcE, because branches "
                        "are decided in execute."),
            (["flopenr #(32) pcreg"], "The PC register becomes a flopenr, enabled by not StallF. "
                                      "During a load stall it keeps its value."),
            (["flopenrc #(96) regD"], "And here is our first pipeline register. 96 bits: the "
                                      "instruction, its PC, and PC plus 4. Not StallD freezes it, "
                                      "FlushD clears it."),
            (["{InstrF, PCF, PCPlus4F}"], "Notice the trick: we glue the signals together with curly "
                                          "braces on the input side, and split them the same way on "
                                          "the output side. One register, many signals."),
        ], size=16, intro="Step two: the fetch stage. Open datapath.v and start at the top.")

        self.step("Step 3: Decode", S_DECODE, [
            (["assign Rs1D"], "Decode takes its fields from InstrD, the instruction stored in IF "
                              "slash ID."),
            (["wr_addr(RdW)"], "The register file is read in decode, but written from write back. "
                               "So the write enable, write address and write data are RegWriteW, RdW "
                               "and ResultW. This is the bug from lesson four. Get it right here."),
            (["negedge"], "And change one word in regfile.v: write on the negative clock edge, so a "
                          "value written in write back can be read in decode in the same cycle."),
        ], intro="Step three: decode.")

        self.step("Step 4: the ID/EX register", S_IDEX, [
            (["floprc #(175) regE"], "ID slash EX is the widest register. The two register values, "
                                     "PC, immediate, PC plus 4, and the three register numbers, which "
                                     "the hazard unit needs."),
            (["floprc #(16) ctrlE"], "The control signals travel in their own register. It is "
                                     "cleared by FlushE too, so a bubble has RegWrite and MemWrite "
                                     "equal to zero and does nothing."),
            (["ALUControlD, ALUSrcD, JalrD, funct3D"], "funct3 travels as well, because the branch "
                                                       "decision in execute needs it, and so does "
                                                       "the data memory for byte and halfword access."),
        ], intro="Step four: the ID slash EX register. Count your bits carefully; a wrong width is "
                 "a classic bug.")

        self.step("Step 5: Execute with forwarding", S_EXEC, [
            (["famux", "fbmux"], "Two forwarding muxes in front of the ALU, controlled by ForwardAE "
                                 "and ForwardBE from the hazard unit."),
            (["srcbmux"], "Careful: the store data is the output of the B forwarding mux, WriteDataE, "
                          "not RD2E. A store needs the forwarded value too."),
            (["always @(*) case (funct3E)"], "The small branch case statement moves out of the "
                                             "controller into execute, and uses funct3E and ZeroE."),
            (["assign PCSrcE"], "And PCSrcE goes back to fetch and to the hazard unit."),
        ], size=16, intro="Step five: execute. This is where forwarding happens.")

        self.step("Step 6: EX/MEM and Memory", S_MEM, [
            (["flopr #(165) regM"], "EX slash MEM uses your plain flopr. It carries everything write "
                                    "back may still need: ALU result, store data, PC plus 4, immediate "
                                    "and branch target, and RdM."),
            (["//   addr = ALUResultM"], "The data memory now gets the M-stage signals. Do not forget "
                                         "funct3M: your testbench currently wires dmem to Instr bits "
                                         "14 to 12, which would now be a different instruction!"),
            (["assign FwdM"], "A special point for YOUR design. lui, auipc and jal do not put their "
                              "result in the ALU result; your result mux picks the immediate, PC "
                              "target or PC plus 4. So we forward FwdM, the value this instruction "
                              "will really write, instead of just ALUResultM."),
        ], size=16, intro="Step six: the memory stage.")

        self.step("Step 7: MEM/WB and Write back", S_WB, [
            (["flopr #(165) regW"], "MEM slash WB is the same shape: now with the read data instead "
                                    "of the store data."),
            (["assign ResultW"], "And the result mux is your old one, just with W signals. ResultW "
                                 "goes to the register file and to the forwarding muxes."),
        ], intro="Step seven: write back, the last stage.")

        self.step("Step 8: the hazard unit", S_HAZ, [
            (["module hazard"], "The hazard unit is one new module. Its inputs are register numbers "
                                "and a few control signals from different stages. This is the only "
                                "place where mixing stage letters is allowed."),
            (["ForwardAE = 2'b10"], "The forwarding rule from lesson five, once for each ALU input."),
            (["wire lwStall"], "The load-use stall from lesson five."),
            (["assign FlushD = PCSrcE"], "And the flushes for branches and jumps from lesson six."),
        ], size=16, intro="Step eight: the hazard unit. You have seen every line of it already.")

        self.step("Step 9: controller and top level", S_CTRL, [
            (["decode only"], "The controller keeps the main decoder and the ALU decoder, and gets "
                              "its inputs from InstrD."),
            (["REMOVE"], "Remove the zero input and the branch logic; they now live in execute."),
            (["replace EVERY x"], "One more thing that will bite you in simulation. maindec uses x, "
                                  "don't care, for signals an instruction does not need. In the "
                                  "single-cycle CPU that was harmless. But the hazard unit looks at "
                                  "ResultSrcE of every instruction. An x there makes the stall signal "
                                  "x, and then the PC becomes x x x. So replace every x in maindec "
                                  "with zero."),
            (["PC        -> PCF"], "In riscv.v, the ports to the memories now come from the right "
                                   "stages: PCF and InstrF for instruction memory, M-stage signals "
                                   "for data memory."),
        ], size=19, intro="Step nine: the controller and the top level.")

        # ------------------------------------------------------------------
        self.chapter("Step 10: test it")
        tests = bullet_list([
            "testbench: dmem funct3 = funct3M; unit tests must run ~5 more cycles per instruction",
            "halt: 'j .' no longer freezes the PC; detect PCSrcE && !JalrE && PCTargetE == PCE",
            "write tiny programs for each hazard:  add->use,  add->_->use,  lw->use,",
            "     taken / not-taken branch,  jal + jalr,  lui->use,  store after add",
            "compare registers with your single-cycle CPU: they must be identical",
            "make bench: CPI goes above 1, Fmax goes up. Write the numbers down!",
        ], size=20).shift(DOWN * 0.1)
        self.say("Step ten: testing. Your testbench was written for a single-cycle CPU, so it needs "
                 "a few changes.", FadeIn(tests[0]))
        self.say("The halt detection waits for the PC to stop changing at j dot. In the pipeline "
                 "the PC keeps moving past it and jumping back, so detect a jump to itself in "
                 "execute instead. But skip jalr: a ret also has offset zero, and it is not a halt!",
                 FadeIn(tests[1]))
        self.say("Then write a tiny test program for every hazard we discussed: back-to-back use, "
                 "use after one instruction, load followed by use, taken and not-taken branches, "
                 "jal and jalr, lui followed by use, and a store right after an add.",
                 FadeIn(tests[2]), FadeIn(tests[3]))
        self.say("The best check of all: the final registers and memory must be exactly the same "
                 "as on your single-cycle CPU. Same program, same answers, only the timing changes.",
                 FadeIn(tests[4]))
        self.say("Finally, run make bench. You should see CPI go above one and Fmax go up. Compare "
                 "the execution time with the single-cycle numbers. That is your result!",
                 FadeIn(tests[5]))
        self.clear_all(keep_title=True)
        proof = VGroup(
            T("This exact recipe was simulated on your 5 benchmark programs:", size=24),
            M("program   single-cycle   pipelined   ratio", size=20, color=DIM),
            M("sum            304 cyc      504 cyc   1.66", size=20),
            M("fib          20712 cyc    31566 cyc   1.52", size=20),
            M("fact           319 cyc      471 cyc   1.48", size=20),
            M("sort          3625 cyc     5750 cyc   1.59", size=20),
            M("bytes         1034 cyc     1636 cyc   1.58", size=20),
            T("all registers and memory identical  -  CPI about 1.54", size=24, color=GOOD),
        ).arrange(DOWN, buff=0.18)
        proof[0].shift(UP * 0.2)
        proof[-1].shift(DOWN * 0.2)
        self.say("And here is some encouragement. The exact code from this lesson was assembled "
                 "and simulated next to your single-cycle CPU on your five benchmark programs. "
                 "Every register and every memory word came out identical, and the pipeline "
                 "needed about 1.54 cycles per instruction, very close to our estimate of 1.5 "
                 "from lesson six.", LaggedStart(*[FadeIn(p) for p in proof], lag_ratio=0.15),
                 run_time=3)
        self.say("If you get stuck, that complete working version is in the animations slash "
                 "solution folder, with a check script that compares it against your single-cycle "
                 "CPU. But try it yourself first. That is where the learning happens.")
        self.clear_all()

        self.outro([
            "New blocks: flopenr, flopenrc, floprc, mux3, hazard.",
            "Datapath split into F, D, E, M, W sections with 4 pipeline registers.",
            "Register file: write from WB (RegWriteW, RdW, ResultW) on negedge.",
            "Branch decision moves to Execute; FwdM handles lui/auipc/jal forwarding.",
            "maindec: no x values. Halt check: PCSrcE && !JalrE && PCTargetE == PCE.",
            "Test every hazard and compare against the single-cycle CPU.",
        ])
        self.say("That is the whole journey, from a single-cycle CPU to a pipelined one. "
                 "Go build it, and have fun!")
