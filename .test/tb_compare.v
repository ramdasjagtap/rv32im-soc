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
//   InstrEn   out  (block RAM, step 15a-1) enable of the instruction memory: ~StallD.
//                  With this port the memory is synchronous: Instr arrives one clock later
//                  and is held while InstrEn = 0. The scripts see the port in riscv.v and
//                  compile with -DSYNC_IMEM.
//   MemFunct3 out  funct3 of the instruction using data memory (lb/lh/lw/...)
//                  NEW: the single-cycle CPU took it from Instr[14:12], which
//                  is the wrong instruction once IF/ID exists.
//
// Also keep the instance names: riscv -> datapath "dp" -> regfile "rf"
// (the registers are read from dut.dp.rf.reg_file_arr at the end).
//
// Plusargs: +hex=FILE (program, required)  +cycles=N (max cycles, default 200000)
//           +haltpc=HEX (your CPU: stop once this address is fetched)
//           +trace (print PC and Instr every cycle)
//
// End of a program: every test ends in "halt: j halt".
//   REF  : halts when the PC stops changing; prints halt_pc and cycles.
//   yours: compare.sh passes that halt_pc and a cycle budget. The halt address
//          can also be fetched on a WRONG path (right behind a taken branch),
//          so "halted" = the last time the PC left {halt, halt+4, halt+8}.
`timescale 1ns/1ps

// one word of the data memory: the reference has one array, code/dmem.v has four byte lanes
`ifdef REF
  `define DMEM(i) dmem_u.dmem_arr[i]
`else
  `define DMEM(i) {dmem_u.lane3.ram[i], dmem_u.lane2.ram[i], dmem_u.lane1.ram[i], dmem_u.lane0.ram[i]}
`endif

module tb_compare;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;

  wire [31:0] PC, Instr, ALUResult, WriteData, ReadData;
  wire        MemWrite;
  wire [2:0]  MemFunct3;
`ifdef SYNC_IMEM
  wire        InstrEn;
`endif

`ifdef REF
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData));
  assign MemFunct3 = Instr[14:12];
`else
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData),
            .MemFunct3(MemFunct3)
`ifdef SYNC_IMEM
            , .InstrEn(InstrEn)
`endif
            );
`endif

`ifdef SYNC_IMEM
  imem imem_u(.clk(clk), .we(1'b0), .waddr(32'h0), .wdata(32'h0), .en(InstrEn), .instr_addr(PC), .instr(Instr));
`else
  imem imem_u(.instr_addr(PC), .instr(Instr));
`endif
  dmem dmem_u(.clk(clk), .wr_en(MemWrite), .funct3(MemFunct3), .addr(ALUResult),
              .wr_data(WriteData), .rd_data(ReadData));

  reg [1023:0] hex;
  integer i, cycles, trace, halted_at, has_haltpc, last_out;
  reg     pc_x_seen = 0;
  reg [31:0] haltpc, prev_pc;

  // the register file array, wherever it sits in the hierarchy
  function [31:0] xreg(input integer n);
    xreg = dut.dp.rf.reg_file_arr[n];
  endfunction

  initial begin
    if (!$value$plusargs("hex=%s", hex)) begin
      $display("usage: vvp sim.vvp +hex=program.hex [+cycles=N] [+trace]");
      $finish;
    end
    if (!$value$plusargs("cycles=%d", cycles)) cycles = 200000;
    has_haltpc = $value$plusargs("haltpc=%h", haltpc);
    halted_at = -1;
    prev_pc = 32'hFFFFFFFF;
    trace = $test$plusargs("trace");
`ifdef VCD
    $dumpfile("tb_compare.vcd");
    $dumpvars(0, tb_compare);
`endif
    #1;
    for (i = 0; i < 512; i = i + 1) imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(hex, imem_u.instr_ram);
    for (i = 0; i < 64; i = i + 1) `DMEM(i) = 32'h0;
    #12 reset = 0;
    last_out = -1;
    for (i = 0; i < cycles && (halted_at < 0 || i < halted_at + 20); i = i + 1) begin
      @(posedge clk); #1;
`ifdef REF
      if (halted_at < 0 && PC === prev_pc) halted_at = i;
`else
      if (!(PC === haltpc || PC === haltpc + 4 || PC === haltpc + 8)) last_out = i;
`endif
      prev_pc = PC;
      if (trace) $display("cycle %0d  PC=%h  Instr=%h", i, PC, Instr);
      if (^PC === 1'bx && !pc_x_seen) begin
        pc_x_seen = 1;
        $display("WARNING: PC became X (unknown) at cycle %0d. Some signal feeding the PC is X;", i);
        $display("WARNING: often an 'x' value from maindec reaching the hazard/branch logic.");
      end
    end
`ifndef REF
    if (has_haltpc && last_out + 1 < cycles) halted_at = last_out + 1;
`endif
    $display("cycles = %0d", halted_at);
`ifdef REF
    $display("halt_pc = %h", PC);
`endif
    for (i = 1; i < 32; i = i + 1) $display("x%0d = %h", i, xreg(i));
    for (i = 0; i < 64; i = i + 1)
      if (`DMEM(i) !== 32'h0) $display("mem[%0d] = %h", i * 4, `DMEM(i));
    $finish;
  end
endmodule
