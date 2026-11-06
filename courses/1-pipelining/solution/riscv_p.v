// riscv_p.v - 5-stage pipelined RV32I core, assembled from the lesson 7 snippets.
// Same ports as riscv.v, renamed by stage. Also needs: pipeline_blocks.v, maindec.v (no x),
// regfile.v (negedge write) from this folder, and from ref/single_cycle: extend adder mux2 alu
// aludec flopr (and imem dmem for the testbench).

module riscv_p(
  input  wire        clk, reset,
  output wire [31:0] PCF,
  input  wire [31:0] InstrF,
  output wire        MemWriteM,
  output wire [31:0] ALUResultM, WriteDataM,
  output wire [2:0]  funct3M,
  input  wire [31:0] ReadDataM
);
  wire [31:0] PCPlus4F, PCBranchF, PCNextF, PCTargetE, ALUResultE;
  wire [31:0] InstrD, PCD, PCPlus4D, RD1D, RD2D, ImmExtD;
  wire [4:0]  Rs1D, Rs2D, RdD, Rs1E, Rs2E, RdE, RdM, RdW;
  wire [31:0] RD1E, RD2E, PCE, ImmExtE, PCPlus4E, SrcAE, SrcBE, WriteDataE;
  wire [31:0] PCPlus4M, ImmExtM, PCTargetM, FwdM;
  wire [31:0] ALUResultW, ReadDataW, PCPlus4W, ImmExtW, PCTargetW, ResultW;
  wire        RegWriteD, MemWriteD, JumpD, BranchD, ALUSrcD, JalrD;
  wire [2:0]  ResultSrcD, ImmSrcD, funct3D;
  wire [3:0]  ALUControlD;
  wire        RegWriteE, MemWriteE, JumpE, BranchE, ALUSrcE, JalrE, ZeroE, PCSrcE;
  wire [2:0]  ResultSrcE, funct3E, ResultSrcM, ResultSrcW;
  wire [3:0]  ALUControlE;
  wire        RegWriteM, RegWriteW;
  reg         BranchTakenE;
  wire [1:0]  ForwardAE, ForwardBE;
  wire        StallF, StallD, FlushD, FlushE;
  wire        LoadE = (ResultSrcE == 3'b001);

  // controller: decode only
  wire [1:0] ALUOpD;
  assign funct3D = InstrD[14:12];
  assign JalrD   = (InstrD[6:0] == 7'b1100111);
  maindec md(.op(InstrD[6:0]), .RegWrite(RegWriteD), .ImmSrc(ImmSrcD), .ALUSrc(ALUSrcD),
             .MemWrite(MemWriteD), .ResultSrc(ResultSrcD), .Branch(BranchD), .ALUOp(ALUOpD),
             .Jump(JumpD));
  aludec ad(.op5(InstrD[5]), .funct3(InstrD[14:12]), .funct7_5(InstrD[30]), .ALUOp(ALUOpD),
            .alucontrol(ALUControlD));

  hazard hu(.Rs1D(Rs1D), .Rs2D(Rs2D), .Rs1E(Rs1E), .Rs2E(Rs2E), .RdE(RdE), .RdM(RdM), .RdW(RdW),
            .PCSrcE(PCSrcE), .LoadE(LoadE), .RegWriteM(RegWriteM), .RegWriteW(RegWriteW),
            .ForwardAE(ForwardAE), .ForwardBE(ForwardBE), .StallF(StallF), .StallD(StallD),
            .FlushD(FlushD), .FlushE(FlushE));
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
endmodule
