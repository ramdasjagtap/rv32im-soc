module aludec(
input op5,
input [2:0]funct3,
input funct7_5,
input [1:0] ALUOp,
output reg [3:0] alucontrol
);

always @(*) begin 
 case(ALUOp)
2'b00: alucontrol = 4'b0000;  // load/store -> ADD 
2'b01: begin 
case(funct3)
3'b000, 3'b001 : alucontrol = 4'b0001;
3'b100, 3'b101 : alucontrol = 4'b0101;
3'b110, 3'b111 : alucontrol = 4'b1001;
default: alucontrol = 4'b0001;
endcase
end
 default: begin
    case(funct3)
      3'b000: alucontrol = (op5 & funct7_5) ? 4'b0001 : 4'b0000;  // SUB: ADD 
      3'b001: alucontrol = 4'b0110;  // SLL 
      3'b010: alucontrol = 4'b0101;  // SLT 
      3'b011: alucontrol = 4'b1001;  // SLTU 
      3'b100: alucontrol = 4'b0100;  // XOR 
      3'b101: alucontrol = funct7_5 ? 4'b1000 : 4'b0111;  // SRA : SRL 
      3'b110: alucontrol = 4'b0011;  // OR 
      3'b111: alucontrol = 4'b0010;  // AND 
    endcase
    end
 endcase
end

endmodule
