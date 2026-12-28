// tb_soc.v - run a C program (built by sw/build.sh) on code/soc.v.
//
// Unlike tb_c.v, the memories, the address decoder and the UART are not here: they
// are the student's imem.v, dmem.v, addr_decoder.v and uart.v inside soc.v. This
// testbench does three things:
//
//   1. load the program: text.hex into soc.imem_u.instr_ram (ROM at 0) and
//      data.hex (.rodata + .data) into the four byte lanes of soc.dmem_u (RAM at 0x0001_0000)
//   2. be the PC on the other end of the uart_tx pin: decode every 8N1 frame and
//      print the character. This is the console: put_char() in sw/runtime.h writes
//      the UART, so what you see here is what the FPGA board will send.
//   3. play the testbench devices on the soc's io_* port (0x1000_0xxx):
//        0x1000_0000  CONSOLE  write: print one character (old programs; the runtime uses the UART)
//        0x1000_0004  EXIT     write: stop the simulation, value = exit code
//        0x1000_0008  CYCLES   read:  clock cycles since reset
//
// The UART runs at CLKS_PER_BIT = 16 here (one character = 160 cycles) so that the
// simulation is fast; on the board it is 434 (50 MHz / 115200 baud).
// It also warns about stores that no device claimed, and about broken frames on uart_tx.
//
// Plusargs: +text=FILE +data=FILE (required)  +cycles=N (limit, default 4000000)
//           +quiet (do not echo the console)
`timescale 1ns/1ps

module tb_soc;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;

  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  reg  [31:0] io_rdata;
  wire        uart_tx;
  reg         uart_rx = 1'b1;                     // the PC sends nothing: idle line

  localparam integer CPB    = 16;                 // uart CLKS_PER_BIT in simulation
  localparam real    BIT_NS = CPB * 10.0;         // one bit in ns (clock period 10 ns)

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
            .io_wdata(io_wdata), .io_rdata(io_rdata), .uart_tx(uart_tx), .uart_rx(uart_rx));

  localparam IMEM_WORDS = 16384;    // imem_u MEM_SIZE in soc.v (64 KB)
  localparam DMEM_WORDS = 16384;    // dmem_u MEM_SIZE in soc.v (64 KB)

  // ---------------- I/O devices ----------------
  reg [31:0] cycles;
  always @(*)
    io_rdata = (io_addr[3:0] == 4'h8) ? cycles : 32'h0;                   // CYCLES

  integer exit_code = -1, exit_cycle = -1, n_chars = 0, quiet = 0;

  // ---------------- the PC on the uart_tx pin: decode 8N1 frames ----------------
  integer bad_frames = 0;
  reg     in_frame = 0;
  always begin : pc_terminal
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    if (!reset) begin
      in_frame = 1;
      #(BIT_NS / 2);                                // middle of the start bit
      if (uart_tx !== 1'b0) bad_frames = bad_frames + 1;
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);                                    // middle of the stop bit
      if (uart_tx !== 1'b1) begin
        bad_frames = bad_frames + 1;
        $display("\nWARNING: frame on uart_tx with a 0 stop bit (data %h) at cycle %0d", d, cycles);
      end
      if (!quiet) $write("%c", d);
      n_chars = n_chars + 1;
      in_frame = 0;
    end
  end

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
    if (!reset && u_soc.MemWrite && !u_soc.is_ram && !u_soc.is_io && !u_soc.is_uart)
      $display("\nWARNING: store to unmapped address %h at cycle %0d (not RAM, not UART, not I/O)",
               u_soc.ALUResult, cycles);
  end

  // ---------------- load the program, run ----------------
  // file names from +text= / +data=: room for 1024 characters. A longer path would be cut
  // off silently by $value$plusargs, so check_file() stops with a clear message instead.
  localparam integer NAME_CHARS = 1024;
  reg [8*NAME_CHARS-1:0] text_file, data_file;
  task check_file(input [8*NAME_CHARS-1:0] name, input [8*4-1:0] what);
    integer fd;
    begin
      if (name[8*NAME_CHARS-1 -: 8] != 0) begin
        $display("ERROR: the +%0s= path is %0d characters or longer; use a shorter (e.g. relative) path",
                 what, NAME_CHARS);
        $finish;
      end
      fd = $fopen(name, "r");
      if (fd == 0) begin
        $display("ERROR: cannot open +%0s=%0s", what, name);
        $finish;
      end
      $fclose(fd);
    end
  endtask
  reg [7:0]    bytes [0:4*DMEM_WORDS-1];
  integer i, max_cycles;
  initial begin
    if (!$value$plusargs("text=%s", text_file) || !$value$plusargs("data=%s", data_file)) begin
      $display("usage: vvp tb_soc.vvp +text=text.hex +data=data.hex [+cycles=N] [+quiet]");
      $finish;
    end
    check_file(text_file, "text");
    check_file(data_file, "data");
    if (!$value$plusargs("cycles=%d", max_cycles)) max_cycles = 4000000;
    quiet = $test$plusargs("quiet");
    #1;   // after imem.v's own $readmemh at time 0
    for (i = 0; i < IMEM_WORDS; i = i + 1) u_soc.imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(text_file, u_soc.imem_u.instr_ram);
    // data.hex is one byte per line; dmem.v has four byte lanes, lane0 = lowest byte
    for (i = 0; i < 4 * DMEM_WORDS; i = i + 1) bytes[i] = 8'h00;
    $readmemh(data_file, bytes);
    for (i = 0; i < DMEM_WORDS; i = i + 1)
      {u_soc.dmem_u.lane3.ram[i], u_soc.dmem_u.lane2.ram[i],
       u_soc.dmem_u.lane1.ram[i], u_soc.dmem_u.lane0.ram[i]}
        = {bytes[4*i+3], bytes[4*i+2], bytes[4*i+1], bytes[4*i]};
    #11 reset = 0;
    wait (exit_code != -1 || cycles >= max_cycles);
    repeat (2) @(posedge clk);
    if (in_frame) wait (!in_frame);               // a character still on the wire
    if (exit_code == -1)
      $display("\nRESULT: did not exit within %0d cycles (PC = %h)", max_cycles, u_soc.PC);
    else
      $display("\nRESULT: exit code %0d after %0d cycles, %0d characters printed",
               exit_code, exit_cycle, n_chars);
    if (bad_frames)
      $display("WARNING: %0d broken frames on uart_tx", bad_frames);
    $finish;
  end
endmodule
