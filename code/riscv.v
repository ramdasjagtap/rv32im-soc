// riscvsingle.v - Single-Cycle RISC-V Processor Core
`default_nettype none
module riscv(
    input  wire        clk,
    input  wire        reset,
    output wire [31:0] PC,
    input  wire [31:0] Instr,
    output wire        MemWrite,
    output wire [31:0] ALUResult,
    output wire [31:0] WriteData,
    input  wire [31:0] ReadData,
    output wire [2:0]  MemFunct3
);

  wire       Jalr;
  wire       ALUSrc, RegWrite, Jump, Zero, PCSrc;
  wire [2:0] ResultSrcD, ResultSrcE, funct3E;
  wire [2:0] ImmSrc;
  wire [3:0] ALUControlD,ALUControlE;
  wire [31:0]InstrD;
  wire       Branch;
  wire JalrD,ALUSrcD, RegWriteD, JumpD,MemWriteD,BranchD;
  wire JalrE,ALUSrcE, RegWriteE, JumpE,MemWriteE,BranchE;

  assign MemFunct3 = funct3E;
  assign MemWrite = MemWriteE;

  // --- Controller (Brain) ---
  controller c (
      .op(InstrD[6:0]),
      .funct3(InstrD[14:12]),
      .funct7b5(InstrD[30]),
      .ResultSrc(ResultSrcD),
      .MemWrite(MemWriteD),
      .Branch(BranchD),
      .ALUSrc(ALUSrcD),
      .RegWrite(RegWriteD),
      .Jump(JumpD),
      .ImmSrc(ImmSrc),
      .ALUControl(ALUControlD),
      .Jalr(JalrD)
  );

  //ID/EX pipeline register (control side)
  floprc #(16) regE_ctrl(
	.clk(clk),
	.reset(reset),
	.clear(1'b0),
	.d({RegWriteD,ResultSrcD,MemWriteD,ALUSrcD,ALUControlD,BranchD,JumpD,JalrD,InstrD[14:12]}),
	.q({RegWriteE,ResultSrcE,MemWriteE,ALUSrcE,ALUControlE,BranchE,JumpE,JalrE,funct3E})
  );


  branchunit bu(
	.funct3(funct3E),
	.zero(Zero),
	.Branch(BranchE),
	.Jump(JumpE),
	.PCSrc(PCSrc)
  );

  // --- Datapath (Muscles & Plumbing) ---
  datapath dp (
      .clk(clk),
      .reset(reset),
      .ResultSrc(ResultSrcE),
      .PCSrc(PCSrc),
      .ALUSrc(ALUSrcE),
      .RegWrite(RegWriteE),
      .ImmSrc(ImmSrc),
      .ALUControl(ALUControlE),
      .Zero(Zero),
      .PC(PC),
      .Instr(Instr),
      .ALUResult(ALUResult),
      .WriteData(WriteData),
      .ReadData(ReadData),
      .Jalr(JalrE),
      .InstrD(InstrD)
  );

endmodule
