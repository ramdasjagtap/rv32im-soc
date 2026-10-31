// flopenr, flopenrc, floprc, mux3 and hazard: exactly the code shown in lesson 7
// NEW FILE code/flopenr.v : register with enable (PC)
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
endmodule
// NEW FILE code/floprc.v : clear only (ID/EX)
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
endmodule
// NEW FILE code/hazard.v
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

