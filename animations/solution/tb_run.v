// tb_run.v - runs one program on the single-cycle core (default) or on the
// pipelined core (-DPIPE) and prints the final registers, memory and cycle count.
// Used by check.sh, which compares the two outputs.
`timescale 1ns/1ps
module tb_run;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;
  wire [31:0] PC, Instr, Addr, WData, RData;
  wire        MemWrite;
  wire [2:0]  F3;
`ifdef PIPE
  riscv_p dut(.clk(clk), .reset(reset), .PCF(PC), .InstrF(Instr), .MemWriteM(MemWrite),
              .ALUResultM(Addr), .WriteDataM(WData), .funct3M(F3), .ReadDataM(RData));
  wire halt = dut.PCSrcE && !dut.JalrE && (dut.PCTargetE == dut.PCE);  // jump to itself
  `define RF dut.rf
`else
  riscv   dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
              .ALUResult(Addr), .WriteData(WData), .ReadData(RData));
  assign F3 = Instr[14:12];
  wire halt = dut.PCSrc && (dut.dp.PCNext == PC);
  `define RF dut.dp.rf
`endif
  imem imem_u(.instr_addr(PC), .instr(Instr));
  dmem dmem_u(.clk(clk), .wr_en(MemWrite), .funct3(F3), .addr(Addr), .wr_data(WData), .rd_data(RData));

  reg [1023:0] hex; integer i, cyc;
  initial begin
    if (!$value$plusargs("hex=%s", hex)) begin $display("usage: +hex=FILE"); $finish; end
    #1;
    for (i = 0; i < 512; i = i + 1) imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(hex, imem_u.instr_ram);
    for (i = 0; i < 64; i = i + 1) dmem_u.dmem_arr[i] = 0;
    #12 reset = 0;
    for (cyc = 0; cyc < 200000 && !halt; cyc = cyc + 1) begin @(posedge clk); #1; end
    $display("cycles %0d", cyc);
    repeat (10) @(posedge clk);   // let the pipeline drain
    #1;
    for (i = 1; i < 32; i = i + 1) $display("x%0d %h", i, `RF.reg_file_arr[i]);
    for (i = 0; i < 64; i = i + 1) $display("mem[%0d] %h", i, dmem_u.dmem_arr[i]);
    $finish;
  end
endmodule
