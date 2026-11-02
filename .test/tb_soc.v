// tb_soc.v - run a C program (built by sw/build.sh) on code/soc.v.
//
// Unlike tb_c.v, the memories and the address decoder are not here: they are
// the student's imem.v, dmem.v and addr_decoder.v inside soc.v. This testbench
// only does two things:
//
//   1. load the program: text.hex into soc.imem_u.instr_ram (ROM at 0) and
//      data.hex (.rodata + .data) into soc.dmem_u.dmem_arr (RAM at 0x0001_0000)
//   2. play the I/O devices on the soc's io_* port (0x1xxx_xxxx):
//        0x1000_0000  CONSOLE  write: print one character
//        0x1000_0004  EXIT     write: stop the simulation, value = exit code
//        0x1000_0008  CYCLES   read:  clock cycles since reset
//
// It also warns about stores that neither RAM nor I/O claimed (is_ram = is_io = 0).
//
// Plusargs: +text=FILE +data=FILE (required)  +cycles=N (limit, default 2000000)
//           +quiet (do not echo the console)
`timescale 1ns/1ps

module tb_soc;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;

  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  reg  [31:0] io_rdata;

  soc u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
            .io_wdata(io_wdata), .io_rdata(io_rdata));

  localparam IMEM_WORDS = 512;      // imem.v MEM_SIZE
  localparam DMEM_WORDS = 4096;     // dmem.v MEM_SIZE (16 KB)

  // ---------------- I/O devices ----------------
  reg [31:0] cycles;
  always @(*)
    io_rdata = (io_addr[3:0] == 4'h8) ? cycles : 32'h0;                   // CYCLES

  integer exit_code = -1, exit_cycle = -1, n_chars = 0, quiet = 0;
  always @(posedge clk) begin
    if (reset) cycles <= 0; else cycles <= cycles + 1;
    if (!reset && io_we) begin
      if (io_addr[3:0] == 4'h0) begin                                       // CONSOLE
        if (!quiet) $write("%c", io_wdata[7:0]);
        n_chars = n_chars + 1;
      end else if (io_addr[3:0] == 4'h4) begin                              // EXIT
        exit_code  = io_wdata;
        exit_cycle = cycles;
      end else
        $display("\nWARNING: store to unused I/O address %h at cycle %0d", io_addr, cycles);
    end
    if (!reset && u_soc.MemWrite && !u_soc.is_ram && !u_soc.is_io)
      $display("\nWARNING: store to unmapped address %h at cycle %0d (not RAM, not I/O)",
               u_soc.ALUResult, cycles);
  end

  // ---------------- load the program, run ----------------
  reg [1023:0] text_file, data_file;
  reg [7:0]    bytes [0:4*DMEM_WORDS-1];
  integer i, max_cycles;
  initial begin
    if (!$value$plusargs("text=%s", text_file) || !$value$plusargs("data=%s", data_file)) begin
      $display("usage: vvp tb_soc.vvp +text=text.hex +data=data.hex [+cycles=N] [+quiet]");
      $finish;
    end
    if (!$value$plusargs("cycles=%d", max_cycles)) max_cycles = 2000000;
    quiet = $test$plusargs("quiet");
    #1;   // after imem.v's own $readmemh at time 0
    for (i = 0; i < IMEM_WORDS; i = i + 1) u_soc.imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(text_file, u_soc.imem_u.instr_ram);
    // data.hex is one byte per line; dmem.v stores 32-bit words, lowest byte first
    for (i = 0; i < 4 * DMEM_WORDS; i = i + 1) bytes[i] = 8'h00;
    $readmemh(data_file, bytes);
    for (i = 0; i < DMEM_WORDS; i = i + 1)
      u_soc.dmem_u.dmem_arr[i] = {bytes[4*i+3], bytes[4*i+2], bytes[4*i+1], bytes[4*i]};
    #11 reset = 0;
    wait (exit_code != -1 || cycles >= max_cycles);
    repeat (2) @(posedge clk);
    if (exit_code == -1)
      $display("\nRESULT: did not exit within %0d cycles (PC = %h)", max_cycles, u_soc.PC);
    else
      $display("\nRESULT: exit code %0d after %0d cycles, %0d characters printed",
               exit_code, exit_cycle, n_chars);
    $finish;
  end
endmodule
