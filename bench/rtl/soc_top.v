// soc_top.v - synthesis top used by the benchmark flows (Vivado, Quartus, Yosys)
//
// riscv core + instruction memory + data memory, wired exactly like tb.v.
// The CPU files are used unchanged.
//
// Instruction memory
//   imem.v holds a fixed program ($readmemh at elaboration), so a synthesis
//   tool constant-folds the ROM into the decoder: instructions the program
//   never uses (and their ALU/shifter/extend logic) disappear and the CPU
//   looks smaller and faster than it is.  By default the wrapper therefore
//   uses imem_load: the same 512 x 32 memory plus a write
//   port for loading a program, so the contents are unknown at synthesis time
//   and the complete datapath is kept.
//   Define IMEM_ROM (make ... SYN_IMEM=rom) to synthesize imem.v with
//   rv32i_test.hex instead.
//
// The core's bus signals are brought out as ports so that nothing is
// optimised away.  Timing is reported for register-to-register paths (PC,
// register file, data memory), which is what limits the clock frequency.
module soc_top (
    input  wire        clk,
    input  wire        reset,
    input  wire        imem_we,      // program load port (unused with IMEM_ROM)
    input  wire [8:0]  imem_waddr,
    input  wire [31:0] imem_wdata,
    output wire [31:0] PC,
    output wire        MemWrite,
    output wire [31:0] ALUResult,
    output wire [31:0] WriteData
);

  wire [31:0] Instr, ReadData;
  wire [2:0] MemFunct3;
  wire       InstrEn;

  riscv dut (
      .clk(clk),
      .reset(reset),
      .PC(PC),
      .Instr(Instr),
      .MemWrite(MemWrite),
      .ALUResult(ALUResult),
      .WriteData(WriteData),
      .ReadData(ReadData),
      .MemFunct3(MemFunct3),
      .InstrEn(InstrEn)
  );

`ifdef IMEM_ROM
  imem imem_u (
      .clk(clk),
      .we(1'b0),
      .waddr(32'h0),
      .wdata(32'h0),
      .en(InstrEn),
      .instr_addr(PC),
      .instr(Instr)
  );
`else
  imem_load imem_u (
      .clk(clk),
      .we(imem_we),
      .waddr(imem_waddr),
      .wdata(imem_wdata),
      .en(InstrEn),
      .instr_addr(PC),
      .instr(Instr)
  );
`endif

  // 64 words, the size the single-cycle CPU and the first pipeline were measured with,
  // so that the numbers compare the CPU and not the size of the data memory
  // (code/dmem.v defaults to 16 KB for the C programs, about 2,000 LUTs of LUT-RAM)
  dmem #(.MEM_SIZE(64)) dmem_u (
      .clk(clk),
      .wr_en(MemWrite),
      .funct3(MemFunct3),
      .addr(ALUResult),
      .wr_data(WriteData),
      .rd_data(ReadData)
  );

endmodule
