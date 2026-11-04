module muldiv(
  input wire [31:0] a,
  input wire [31:0] b,
  input wire [2:0] funct3,
  output reg [31:0] result
);

reg sign_a, sign_b;
wire [32:0] a33, b33;
wire [65:0] p;

assign a33 = {sign_a & a[31], a};
assign b33 = {sign_b & b[31], b};
assign p = $signed(a33) * $signed(b33);

always @(*) begin
  case(funct3)
    3'b001: begin sign_a = 1'b1; sign_b = 1'b1; end
    3'b010: begin sign_a = 1'b1; sign_b = 1'b0; end
    3'b011: begin sign_a = 1'b0; sign_b = 1'b0; end
    3'b000: begin sign_a = 1'b0; sign_b = 1'b0; end
    default: begin sign_a = 1'b0; sign_b = 1'b0; end
  endcase
end


always @(*) begin
  case(funct3)
  3'b000: result = p[31:0];  // mul
  3'b001: result = p[63:32]; // mulh
  3'b010: result = p[63:32]; // mulhsu
  3'b011: result = p[63:32]; // mulhu
  // div
  3'b100: begin
    if(b==0) result = 32'hFFFF_FFFF;
    else if(a == 32'h8000_0000 && b == 32'hFFFF_FFFF) result = 32'h8000_0000; 
    else result = $signed(a) / $signed(b);
  end  
  // divu
  3'b101: begin 
    if(b == 0) result = 32'hFFFF_FFFF;
    else result = a / b;
  end 
    
  // rem
  3'b110: begin 
    if(b == 0) begin 
      result = a;
  end else if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF) begin
      result = 32'h0;
  end else begin
      result = ($signed(a)  % $signed(b));
    end
  end 
  
  3'b111: result = (b == 0) ? a : a % b; // remu
  default: result = 0;
  endcase
end


endmodule
