// controller.v - RISC-V Single-Cycle Controller
module controller (
    input  wire [6:0] op,
    input  wire [2:0] funct3,
    input  wire       funct7b5,
    input  wire       zero,
    output wire [2:0] ResultSrc,
    output wire       MemWrite,
    output wire       PCSrc,
    output wire       ALUSrc,
    output wire       RegWrite,
    output wire       Jump,
    output wire [2:0] ImmSrc,
    output wire [3:0] ALUControl,
    output wire       Jalr
);

  wire [1:0] ALUOp;
  wire       Branch;

  // Instantiate Main Decoder
  maindec md (
    .op(op),
    .RegWrite(RegWrite),
    .ImmSrc(ImmSrc),
    .ALUSrc(ALUSrc),
    .MemWrite(MemWrite),
    .ResultSrc(ResultSrc),
    .Branch(Branch),
    .ALUOp(ALUOp),
    .Jump(Jump)
  );

  // Instantiate ALU Decoder
  aludec ad (
    .op5(op[5]),
    .funct3(funct3),
    .funct7_5(funct7b5),
    .ALUOp(ALUOp),
    .alucontrol(ALUControl)
  );

  // branch 
reg BranchTaken;
always @(*) begin 
  case(funct3)
  3'b000: BranchTaken = zero; // beq
  3'b001: BranchTaken = !zero; // bne
  3'b100: BranchTaken = !zero; // blt
  3'b101: BranchTaken = zero; // bge
  3'b110: BranchTaken = !zero; // bltu
  3'b111: BranchTaken = zero; // bgeu
default: BranchTaken = 1'b0;
endcase
end

  // Branch & Jump PC control
  assign PCSrc = (Branch & BranchTaken) | Jump;

  //jalr 
  assign Jalr = (op == 7'b1100111);

endmodule
