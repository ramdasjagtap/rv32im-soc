// tb_compare.v - run one program and print the final registers and data memory.
//
// Compiled twice by .test/compare.sh:
//   -DREF : ref/single_cycle  (the golden single-cycle CPU)
//   (none): code/             (your pipelined CPU)
// The script then compares the two printouts line by line.
//
// Port contract for code/riscv.v (keep these names while you pipeline it):
//   PC        out  address of the instruction being FETCHED        (PCF)
//   Instr     in   the fetched instruction                         (InstrF)
//   MemWrite  out  write enable of the instruction in data memory
//   ALUResult out  data memory address
//   WriteData out  data to store
//   ReadData  in   data loaded from memory
//   MemFunct3 out  funct3 of the instruction using data memory (lb/lh/lw/...)
//                  NEW: the single-cycle CPU took it from Instr[14:12], which
//                  is the wrong instruction once IF/ID exists.
//
// Also keep the instance names: riscv -> datapath "dp" -> regfile "rf"
// (the registers are read from dut.dp.rf.reg_file_arr at the end).
//
// Plusargs: +hex=FILE (program, required)  +cycles=N (default 3000)
//           +trace (print PC and Instr every cycle)
`timescale 1ns/1ps

module tb_compare;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;

  wire [31:0] PC, Instr, ALUResult, WriteData, ReadData;
  wire        MemWrite;
  wire [2:0]  MemFunct3;

`ifdef REF
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData));
  assign MemFunct3 = Instr[14:12];
`else
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData),
            .MemFunct3(MemFunct3));
`endif

  imem imem_u(.instr_addr(PC), .instr(Instr));
  dmem dmem_u(.clk(clk), .wr_en(MemWrite), .funct3(MemFunct3), .addr(ALUResult),
              .wr_data(WriteData), .rd_data(ReadData));

  reg [1023:0] hex;
  integer i, cycles, trace;
  reg     pc_x_seen = 0;

  // the register file array, wherever it sits in the hierarchy
  function [31:0] xreg(input integer n);
    xreg = dut.dp.rf.reg_file_arr[n];
  endfunction

  initial begin
    if (!$value$plusargs("hex=%s", hex)) begin
      $display("usage: vvp sim.vvp +hex=program.hex [+cycles=N] [+trace]");
      $finish;
    end
    if (!$value$plusargs("cycles=%d", cycles)) cycles = 3000;
    trace = $test$plusargs("trace");
    #1;
    for (i = 0; i < 512; i = i + 1) imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(hex, imem_u.instr_ram);
    for (i = 0; i < 64; i = i + 1) dmem_u.dmem_arr[i] = 32'h0;
    #12 reset = 0;
    for (i = 0; i < cycles; i = i + 1) begin
      @(posedge clk); #1;
      if (trace) $display("cycle %0d  PC=%h  Instr=%h", i, PC, Instr);
      if (^PC === 1'bx && !pc_x_seen) begin
        pc_x_seen = 1;
        $display("WARNING: PC became X (unknown) at cycle %0d. Some signal feeding the PC is X;", i);
        $display("WARNING: often an 'x' value from maindec reaching the hazard/branch logic.");
      end
    end
    for (i = 1; i < 32; i = i + 1) $display("x%0d = %h", i, xreg(i));
    for (i = 0; i < 64; i = i + 1)
      if (dmem_u.dmem_arr[i] !== 32'h0) $display("mem[%0d] = %h", i * 4, dmem_u.dmem_arr[i]);
    $finish;
  end
endmodule
