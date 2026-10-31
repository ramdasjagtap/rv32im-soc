// riscvsingle.v - Single-Cycle RISC-V Processor Core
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
  wire [2:0] ResultSrc;
  wire [2:0] ImmSrc;
  wire [3:0] ALUControl;
  wire [31:0]InstrD;
  wire       Branch;

  assign MemFunct3 = InstrD[14:12];

  // --- Controller (Brain) ---
  controller c (
      .op(InstrD[6:0]),
      .funct3(InstrD[14:12]),
      .funct7b5(InstrD[30]),
      .ResultSrc(ResultSrc),
      .MemWrite(MemWrite),
      .Branch(Branch),
      .ALUSrc(ALUSrc),
      .RegWrite(RegWrite),
      .Jump(Jump),
      .ImmSrc(ImmSrc),
      .ALUControl(ALUControl),
      .Jalr(Jalr)
  );

  branchunit bu(
	.funct3(InstrD[14:12]),
	.zero(Zero),
	.Branch(Branch),
	.Jump(Jump),
	.PCSrc(PCSrc)
  );

  // --- Datapath (Muscles & Plumbing) ---
  datapath dp (
      .clk(clk),
      .reset(reset),
      .ResultSrc(ResultSrc),
      .PCSrc(PCSrc),
      .ALUSrc(ALUSrc),
      .RegWrite(RegWrite),
      .ImmSrc(ImmSrc),
      .ALUControl(ALUControl),
      .Zero(Zero),
      .PC(PC),
      .Instr(Instr),
      .ALUResult(ALUResult),
      .WriteData(WriteData),
      .ReadData(ReadData),
      .Jalr(Jalr),
      .InstrD(InstrD)
  );

endmodule
