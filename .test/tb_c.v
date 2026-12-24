// tb_c.v - run a C program (built by sw/build.sh) on the CPU.
//
// The core is used unchanged. Everything a C program needs that is not the
// CPU lives here, around it:
//
//   ROM  0x0000_0000  64 KB  instruction memory, loaded with text.hex
//   RAM  0x0001_0000  64 KB  data memory (byte addressed, lb/lh/lw/sb/sh/sw),
//                            preloaded with data.hex (.rodata + .data)
//   I/O  0x1000_0000  CONSOLE  write: print one character
//        0x1000_0004  EXIT     write: stop the simulation, value = exit code
//        0x1000_0008  CYCLES   read:  clock cycles since reset
//        0x1000_1000  UART     an ideal one: a write to TXDATA (+0) prints at once,
//                              STATUS (+4) always reads 0 (never busy, nothing received).
//                              The SoC test (tb_soc.v) uses the student's real uart.v.
//
// Compiled twice by .test/run_c.sh: -DREF for ref/single_cycle, and without
// for the pipelined CPU in code/ (which has the MemFunct3 port).
//
// Plusargs: +text=FILE +data=FILE (required)  +cycles=N (limit, default 2000000)
//           +quiet (do not echo the console)
`timescale 1ns/1ps

module tb_c;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;

  wire [31:0] PC, Instr, ALUResult, WriteData;
  reg  [31:0] ReadData;
  wire        MemWrite;
  wire [2:0]  funct3;
`ifdef SYNC_IMEM
  wire        InstrEn;                  // block RAM (step 15a-1): the ROM answers one clock later
`endif

`ifdef REF
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData));
  assign funct3 = Instr[14:12];          // single-cycle: the instruction in flight
`else
  riscv dut(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite),
            .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData),
            .MemFunct3(funct3)            // pipeline: funct3 of the instruction in MEM
`ifdef SYNC_IMEM
            , .InstrEn(InstrEn)
`endif
            );
`endif

  // ---------------- ROM: instructions ----------------
  reg [31:0] rom [0:16383];
  wire [31:0] rom_word = (PC[31:16] == 0) ? rom[PC[15:2]] : 32'h00000013;
`ifdef SYNC_IMEM
  reg [31:0] instr_q;
  always @(posedge clk) if (InstrEn) instr_q <= rom_word;
  assign Instr = instr_q;
`else
  assign Instr = rom_word;
`endif

  // ---------------- address decoding ----------------
  wire        is_ram = (ALUResult[31:16] == 16'h0001);       // 0x0001_0000 .. 0x0001_FFFF
  wire        is_uart = (ALUResult[31:12] == 20'h10001);    // 0x1000_1000 .. 0x1000_1FFF
  wire        is_io  = (ALUResult[31:28] == 4'h1) && !is_uart;
  wire [15:0] a      = ALUResult[15:0];

  // ---------------- RAM: data, byte addressed ----------------
  reg  [7:0]  ram [0:65535];
  reg  [31:0] cycles;
  wire [31:0] w = {ram[a + 3], ram[a + 2], ram[a + 1], ram[a]};

  reg [31:0] rdata;                      // what the address selects now
  // (not ram[] inside the always @(*): it would be sensitive to all 65536 bytes, very slow)
  always @(*) begin
    if (is_ram)
      case (funct3)
        3'b000:  rdata = {{24{w[7]}}, w[7:0]};                              // lb
        3'b001:  rdata = {{16{w[15]}}, w[15:0]};                            // lh
        3'b100:  rdata = {24'b0, w[7:0]};                                   // lbu
        3'b101:  rdata = {16'b0, w[15:0]};                                  // lhu
        default: rdata = w;                                                 // lw
      endcase
    else if (is_io && ALUResult[3:0] == 4'h8)
      rdata = cycles;                                                    // CYCLES
    else
      rdata = 32'h0;
  end
`ifdef SYNC_DMEM
  // block RAM (step 15a-2): the data arrives one clock later, in write-back
  always @(posedge clk) ReadData <= rdata;
`else
  always @(*) ReadData = rdata;
`endif

  // ---------------- writes: RAM and I/O ----------------
  integer exit_code = -1, exit_cycle = -1, n_chars = 0, quiet = 0;
  always @(posedge clk) begin
    if (reset) cycles <= 0; else cycles <= cycles + 1;
    if (!reset && MemWrite) begin
      if (is_ram) begin
        ram[a] <= WriteData[7:0];
        if (funct3 != 3'b000) ram[a + 1] <= WriteData[15:8];               // sh, sw
        if (funct3 == 3'b010) begin ram[a + 2] <= WriteData[23:16];         // sw
                                    ram[a + 3] <= WriteData[31:24]; end
      end else if ((is_io || is_uart) && ALUResult[3:0] == 4'h0) begin      // CONSOLE, UART TXDATA
        if (!quiet) $write("%c", WriteData[7:0]);
        n_chars = n_chars + 1;
      end else if (is_uart) begin                                           // UART STATUS: ignored
      end else if (is_io && ALUResult[3:0] == 4'h4) begin                    // EXIT
        exit_code  = WriteData;
        exit_cycle = cycles;
      end else
        $display("\nWARNING: store to unmapped address %h at cycle %0d", ALUResult, cycles);
    end
  end

  // ---------------- run ----------------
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
  integer i, max_cycles;
  initial begin
    if (!$value$plusargs("text=%s", text_file) || !$value$plusargs("data=%s", data_file)) begin
      $display("usage: vvp tb_c.vvp +text=text.hex +data=data.hex [+cycles=N] [+quiet]");
      $finish;
    end
    check_file(text_file, "text");
    check_file(data_file, "data");
    if (!$value$plusargs("cycles=%d", max_cycles)) max_cycles = 2000000;
    quiet = $test$plusargs("quiet");
    for (i = 0; i < 16384; i = i + 1) rom[i] = 32'h00000013;
    for (i = 0; i < 65536; i = i + 1) ram[i] = 8'h00;
    $readmemh(text_file, rom);
    $readmemh(data_file, ram);
    #12 reset = 0;
    wait (exit_code != -1 || cycles >= max_cycles);
    repeat (2) @(posedge clk);
    if (exit_code == -1)
      $display("\nRESULT: did not exit within %0d cycles (PC = %h)", max_cycles, PC);
    else
      $display("\nRESULT: exit code %0d after %0d cycles, %0d characters printed",
               exit_code, exit_cycle, n_chars);
    $finish;
  end
endmodule
