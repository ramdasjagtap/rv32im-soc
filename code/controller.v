// controller.v - RISC-V Single-Cycle Controller
module controller (
    input  wire [6:0] op,
    input  wire [2:0] funct3,
    input  wire       funct7b5,
    output wire [2:0] ResultSrc,
    output wire       MemWrite,
    output wire       ALUSrc,
    output wire       RegWrite,
    output wire       Jump,
    output wire [2:0] ImmSrc,
    output wire [3:0] ALUControl,
    output wire       Jalr,
    output wire       Branch,
    input  wire [6:0] funct7,
    output wire       MulDiv,
    output wire       Csr,
    output wire       Illegal
);

    wire [1:0] ALUOp;
    wire       IllegalOp;
    wire       BadShift;

    assign BadShift = (op == 7'b0010011) && (((funct3 == 3'b001) && (funct7 != 7'b0000000)) || ((funct3 == 3'b101) && (funct7 !=7'b0000000) &&(funct7 != 7'b0100000)));
    assign MulDiv = (op == 7'b0110011) && (funct7 == 7'b0000001);
    assign Csr = (op == 7'b1110011) && (funct3 != 3'b000);
    assign Illegal = IllegalOp | BadShift;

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
        .Jump(Jump),
        .Illegal(IllegalOp)
    );

    // Instantiate ALU Decoder
    aludec ad (
        .op5(op[5]),
        .funct3(funct3),
        .funct7_5(funct7b5),
        .ALUOp(ALUOp),
        .alucontrol(ALUControl)
    );

    //jalr 
    assign Jalr = (op == 7'b1100111);

endmodule
