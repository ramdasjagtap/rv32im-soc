// imem_load.v - loadable instruction memory for synthesis benchmarking
//
// Same read behaviour as imem.v (MEM_SIZE x 32, read at the clock edge while en = 1
// since step 15a-1, word address = instr_addr[..:2]) plus a synchronous write port, so a synthesis
// tool cannot constant-fold the program into the CPU.  See soc_top.v.
module imem_load #(parameter MEM_SIZE = 512, AW = $clog2(MEM_SIZE))(
  input         clk,
  input         we,
  input  [AW-1:0] waddr,
  input  [31:0] wdata,
  input         en,
  input  [31:0] instr_addr,
  output reg [31:0] instr
);

  (* ram_style = "block" *) reg [31:0] instr_ram [0:MEM_SIZE-1];

  always @(posedge clk)
    if (we) instr_ram[waddr] <= wdata;

  always @(posedge clk)
    if (en) instr <= instr_ram[instr_addr[AW+1:2]];

endmodule
