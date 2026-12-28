// tb_imem_write.v - step 8e-1: imem gets a write port (for the bootloader)
//
//   imem.v:  input clk, we, input [31:0] waddr, wdata   (plus instr_addr / instr as before)
//            a store writes the WHOLE word: instr_ram[waddr[AW+1:2]] <= wdata   (sw only)
//   addr_decoder.v:  is_imem = 1 for 0x0000_0000 .. 0x0000_FFFF (64 KB since step 15a-3)
//   soc.v:   imem_u gets clk, we = MemWrite & is_imem, waddr / wdata from the data bus
//
// The program .test/boot/imem_write.S writes a 4-instruction routine at 0x100, makes
// decoy stores to 0x900 and to RAM, and jumps to 0x100; the routine stores 42 to EXIT.
// Checks: every store to imem is seen with the right address and data, the RAM decoy
// is not a write to imem, the memories are 64 KB (nothing wraps around), the four words are in instr_ram[64..67], and the routine runs.
//
// Run:  make test-imem-write         (ARGS=+verbose: every imem write)
`timescale 1ns/1ps

module tb_imem_write;
  reg clk = 0, reset = 1;
  always #5 clk = ~clk;
  wire io_we, uart_tx;
  wire [31:0] io_addr, io_wdata;

  soc #(.CLKS_PER_BIT(16)) dut(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                               .io_wdata(io_wdata), .io_rdata(32'h0), .uart_tx(uart_tx), .uart_rx(1'b1));

  integer pass = 0, fail = 0, verbose = 0, cycles = 0;
  task ok(input [8*130-1:0] what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input [8*130-1:0] what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  localparam [31:0] W0 = 32'h02a00513, W1 = 32'h100002b7, W2 = 32'h00a2a223, W3 = 32'h0000006f;

  // watch the imem write port
  integer n_wr = 0, n_wr_decoy = 0;
  reg [31:0] wa [0:7];
  reg [31:0] wd [0:7];
  always @(posedge clk) if (!reset) begin
    cycles = cycles + 1;
    if (dut.imem_u.we === 1'b1) begin
      if (dut.imem_u.waddr === 32'h0001_0100) n_wr_decoy = n_wr_decoy + 1;
      if (n_wr < 8) begin wa[n_wr] = dut.imem_u.waddr; wd[n_wr] = dut.imem_u.wdata; end
      n_wr = n_wr + 1;
      if (verbose) $display("      cycle %3d  imem write: waddr %h  wdata %h", cycles,
                            dut.imem_u.waddr, dut.imem_u.wdata);
    end
  end
  integer exit_code = -1;
  always @(posedge clk) if (!reset && io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;

  reg [8*256-1:0] hexfile;
  integer i;
  // one word of the data memory: dmem.v has four byte lanes
  function [31:0] dmem_word(input integer i);
    dmem_word = {dut.dmem_u.lane3.ram[i], dut.dmem_u.lane2.ram[i],
                 dut.dmem_u.lane1.ram[i], dut.dmem_u.lane0.ram[i]};
  endfunction

  initial begin
    verbose = $test$plusargs("verbose");
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_imem_write.vvp +hex=imem_write.hex   (make test-imem-write does this)");
      $finish;
    end
    #1;
    for (i = 0; i < 16384; i = i + 1) dut.imem_u.instr_ram[i] = 32'h00000013;   // nop
    $readmemh(hexfile, dut.imem_u.instr_ram);
    #20 reset = 0;
    begin : run
      fork
        begin wait (exit_code != -1); disable run; end
        begin repeat (2000) @(posedge clk); disable run; end
      join
    end
    repeat (2) @(posedge clk);

    // 1. the four stores reached the write port, in order, with byte address and data
    if (n_wr >= 4 && wa[0] === 32'h100 && wd[0] === W0 && wa[1] === 32'h104 && wd[1] === W1
        && wa[2] === 32'h108 && wd[2] === W2)
      ok("the stores to 0x100, 0x104, 0x108 reach imem's write port with the right data");
    else begin
      bad("each sw to 0x100.. must give we = 1 with waddr = the address and wdata = the data");
      $display("      imem writes seen: %0d", n_wr);
      for (i = 0; i < n_wr && i < 4; i = i + 1) $display("      write %0d: waddr %h  wdata %h", i, wa[i], wd[i]);
      if (n_wr == 0) $display("      we never went to 1: is it MemWrite & is_imem in soc.v? is is_imem connected?");
    end
    // 2. the decoy
    if (n_wr_decoy == 0) ok("the store to RAM at 0x1_0100 does not write imem");
    else bad("the store to 0x1_0100 wrote imem: is_imem must cover only 0x0000_0000 .. 0x0000_FFFF");
    // 2b. the sizes
    if (dut.imem_u.instr_ram[576] === 32'hFFFF_FFFF) ok("the store to 0x900 lands in instr_ram[576]: imem is bigger than 2 KB");
    else bad("the store to 0x900 must land in instr_ram[576]: MEM_SIZE of imem_u, or is_imem?");
    if (dut.imem_u.instr_ram[8256] === 32'hFFFF_FFFF) ok("the store to 0x8100 lands in instr_ram[8256]: imem is bigger than 32 KB");
    else bad("the store to 0x8100 must land in instr_ram[8256]: is imem_u's MEM_SIZE 64 KB, counted in words?");
    if (dmem_word(0) === 32'h11 && dmem_word(4096) === 32'h22 && dmem_word(16383) === 32'h33)
      ok("stores to 0x1_0000, 0x1_4000 and 0x1_FFFC land in three different rows: dmem is 64 KB");
    else begin
      bad("stores to 0x1_0000, 0x1_4000, 0x1_FFFC must land in dmem rows [0], [4096], [16383]: MEM_SIZE of dmem_u, or is_ram?");
      $display("      dmem row [0] = %h, [4096] = %h, [16383] = %h, expected 11, 22, 33", dmem_word(0),
               dmem_word(4096), dmem_word(16383));
    end
    // 3. the contents
    if (dut.imem_u.instr_ram[64] === W0 && dut.imem_u.instr_ram[65] === W1 &&
        dut.imem_u.instr_ram[66] === W2 && dut.imem_u.instr_ram[67] === W3)
      ok("instr_ram[64..67] hold the routine (byte address 0x100 = word 64)");
    else begin
      bad("instr_ram[64..67] must hold the four words written to 0x100..0x10c");
      $display("      instr_ram[64..67] = %h %h %h %h, expected %h %h %h %h", dut.imem_u.instr_ram[64],
               dut.imem_u.instr_ram[65], dut.imem_u.instr_ram[66], dut.imem_u.instr_ram[67], W0, W1, W2, W3);
      for (i = 0; i < 16384; i = i + 1)
        if (dut.imem_u.instr_ram[i] === W0 && i != 64)
          $display("      the first word landed in instr_ram[%0d]: the index must be the WORD address, waddr[AW+1:2]", i);
    end
    // 4. it runs
    if (exit_code == 42) ok("the CPU jumped to 0x100 and ran the routine: EXIT = 42");
    else if (exit_code == -1) begin
      bad("the routine at 0x100 never stored to EXIT");
      $display("      PC = %h; if it is far past 0x110 the CPU ran into nops: the routine is not in imem", dut.PC);
    end else begin
      bad("the routine stored a wrong value to EXIT");
      $display("      EXIT = %0d, expected 42", exit_code);
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
