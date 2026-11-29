module maindec (
    input      [6:0] op,
    output reg       RegWrite,
    ALUSrc,
    MemWrite,
    Branch,
    Jump,
    output reg [2:0] ImmSrc,
    ResultSrc,
    output reg [1:0] ALUOp,
    output reg       Illegal

);

    always @(*) begin
        case (op)
            7'b0000011: begin  //load 
                RegWrite  = 1;
                ImmSrc    = 3'b000;
                ALUSrc    = 1;
                MemWrite  = 0;
                ResultSrc = 3'b001;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b0100011: begin  // store 
                RegWrite  = 0;
                ImmSrc    = 3'b001;
                ALUSrc    = 1;
                MemWrite  = 1;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b0110011: begin  // R type
                RegWrite  = 1;
                ImmSrc    = 3'b000;
                ALUSrc    = 0;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b10;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b1100011: begin  // Branch 
                RegWrite  = 0;
                ImmSrc    = 3'b010;
                ALUSrc    = 0;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 1;
                ALUOp     = 2'b01;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b0010011: begin  // I type 
                RegWrite  = 1;
                ImmSrc    = 3'b000;
                ALUSrc    = 1;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b10;
                Jump      = 0;
                Illegal   = 0;
            end

            7'b1101111: begin  // Jal
                RegWrite  = 1;
                ImmSrc    = 3'b011;
                ALUSrc    = 0;
                MemWrite  = 0;
                ResultSrc = 3'b010;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 1;
                Illegal   = 0;
            end
            7'b1100111: begin  // Jalr
                RegWrite  = 1;
                ImmSrc    = 3'b000;
                ALUSrc    = 1;
                MemWrite  = 0;
                ResultSrc = 3'b010;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 1;
                Illegal   = 0;
            end

            7'b0110111: begin  //lui 
                RegWrite  = 1;
                ImmSrc    = 3'b100;
                ALUSrc    = 1'b0;
                MemWrite  = 0;
                ResultSrc = 3'b011;
                Branch    = 0;
                ALUOp     = 1'b0;
                Jump      = 0;
                Illegal   = 0;
            end

            7'b0010111: begin  // auipc 
                RegWrite  = 1;
                ImmSrc    = 3'b100;
                ALUSrc    = 1'b0;
                MemWrite  = 0;
                ResultSrc = 3'b100;
                Branch    = 0;
                ALUOp     = 1'b0;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b1110011: begin
                RegWrite  = 1;
                ImmSrc    = 3'b000;
                ALUSrc    = 1'b0;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 0;
                Illegal   = 0;
            end
            7'b0001111: begin
                RegWrite  = 0;
                ImmSrc    = 3'b000;
                ALUSrc    = 1'b0;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 0;
                Illegal   = 0;
            end
            default: begin  //unknown 
                RegWrite  = 0;
                ImmSrc    = 3'b000;
                ALUSrc    = 1'b0;
                MemWrite  = 0;
                ResultSrc = 3'b000;
                Branch    = 0;
                ALUOp     = 2'b00;
                Jump      = 0;
                Illegal   = 1;
            end
        endcase
    end

endmodule
