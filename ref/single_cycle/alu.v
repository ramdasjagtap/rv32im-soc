module alu #(parameter WIDTH = 32) (
  input [WIDTH-1:0] a, b,
  input [3:0] alucontrol,
  output reg [WIDTH-1:0] alu_out,
  output zero
);

 always @(*) begin
   case(alucontrol)
   4'b0000: begin
    alu_out = a + b;
   end

   4'b0001: begin
    alu_out = a - b;
   end

   4'b0010: begin 
    alu_out = a & b;
   end

   4'b0011: begin 
    alu_out = a | b;
   end

   4'b0100: begin
    alu_out = a ^ b; 
   end

  4'b0101: begin 
    alu_out = $signed(a) < $signed(b) ? 32'b1 : 32'b0;
   end

  4'b0110: begin 
     alu_out = a << b[4:0];
    end
 
  4'b0111: begin
    alu_out = a >> b[4:0];
  end

  4'b1000: begin
    alu_out = $signed(a) >>> b[4:0];
  end

  4'b1001: begin
   alu_out = (a < b) ? 32'b1 : 32'b0;
  end

   default: begin
    alu_out = 32'b0;
    end
   endcase
 end

 assign zero = (alu_out == 32'b0);

endmodule
