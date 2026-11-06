// tb_boot.v - step 8e-2: the bootloader (boot/boot_start.S + boot/boot.c) on code/soc.v
//
// imem holds ONLY the bootloader, through soc's TEXT_HEX parameter (imem.v INIT_FILE), as
// it will on the board. This testbench is the PC on the serial line. It sends:
//   1. a few junk bytes (the bootloader must skip everything until 0x55)
//   2. a packet with a WRONG checksum   -> the board must answer 'E' and not run it
//   3. the good packet of boot/test_prog.S (linked at 0x200, with a string in .data)
//                                       -> the board answers 'K', then the program prints
//                                          "Loaded!\n" (from dmem) and stores 7 to EXIT
// All bytes are sent back to back, at CLKS_PER_BIT = 16: the bootloader must handle each
// byte within one frame (160 cycles), because the UART holds only one received byte.
//
// Run:  make test-boot                   (ARGS=+verbose: every byte in both directions)
`timescale 1ns/1ps

module tb_boot #(parameter BOOT_HEX = "boot.hex");
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 10.0;

  reg  clk = 0, reset = 1;
  always #5 clk = ~clk;
  wire io_we, uart_tx;
  wire [31:0] io_addr, io_wdata;
  reg  uart_rx = 1;

  soc #(.CLKS_PER_BIT(CPB), .TEXT_HEX(BOOT_HEX)) dut(.clk(clk), .reset(reset), .io_we(io_we),
      .io_addr(io_addr), .io_wdata(io_wdata), .io_rdata(32'h0), .uart_tx(uart_tx), .uart_rx(uart_rx));

  integer pass = 0, fail = 0, verbose = 0, cycles = 0;
  task ok(input [8*96-1:0] what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input [8*96-1:0] what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask
  always @(posedge clk) if (!reset) cycles = cycles + 1;

  // ---------------- the PC: receive on uart_tx ----------------
  reg [7:0] got [0:255];
  integer n_got = 0;
  always begin : pc_rx
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    if (!reset) begin
      #(BIT_NS / 2);
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);
      got[n_got % 256] = d;
      n_got = n_got + 1;
      if (verbose) $display("      cycle %6d  board -> PC  %h '%c'", cycles, d, (d >= 8'h20 && d < 8'h7f) ? d : 8'h2e);
    end
  end

  // ---------------- the PC: send on uart_rx ----------------
  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask
  reg [7:0] good [0:4095];
  reg [7:0] badp [0:4095];
  integer n_good, n_bad;
  task send_packet(input integer which, input integer n);
    integer k;
    begin
      for (k = 0; k < n; k = k + 1) pc_send(which ? good[k] : badp[k]);
    end
  endtask

  // ---------------- watchers ----------------
  integer exit_code = -1;
  always @(posedge clk) if (!reset && io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
  integer overruns = 0;                                   // a byte arrived before the last one was read
  always @(posedge clk) if (!reset && dut.ut.valid === 1'b1 && dut.ut.rx_valid === 1'b1) overruns = overruns + 1;
  integer imem_writes = 0, ram_writes = 0;
  always @(posedge clk) if (!reset && dut.MemWrite) begin
    if (dut.ALUResult[31:11] == 0) imem_writes = imem_writes + 1;
    if (dut.ALUResult[31:14] == 18'h4) ram_writes = ram_writes + 1;
  end

  task wait_got(input integer n, input integer max_cycles);
    fork : w
      begin wait (n_got >= n); disable w; end
      begin repeat (max_cycles) @(posedge clk); disable w; end
    join
  endtask
  function [8*24-1:0] text(input integer first, input integer n);
    integer k;
    begin
      text = "";
      for (k = 0; k < n && first + k < n_got; k = k + 1)
        text = {text, (got[(first + k) % 256] == 8'h0a) ? "\\n" :
                      (got[(first + k) % 256] >= 8'h20 && got[(first + k) % 256] < 8'h7f) ? {got[(first + k) % 256]} : "?"};
    end
  endfunction

  // do the 8 bytes from got[first] spell `exp`?
  function got_is(input integer first, input [8*8-1:0] exp);
    integer k;
    begin
      got_is = 1;
      for (k = 0; k < 8; k = k + 1)
        if (got[(first + k) % 256] !== exp[8 * (7 - k) +: 8]) got_is = 0;
    end
  endfunction

  reg [8*256-1:0] gfile, bfile;
  integer i, n0, ov0, iw0;
  initial begin
    verbose = $test$plusargs("verbose");
    if (!$value$plusargs("good=%s", gfile) || !$value$plusargs("bad=%s", bfile)) begin
      $display("usage: vvp tb_boot.vvp +good=good.hex +bad=bad.hex   (make test-boot does this)");
      $finish;
    end
    for (i = 0; i < 4096; i = i + 1) begin good[i] = 8'hxx; badp[i] = 8'hxx; end
    $readmemh(gfile, good);
    $readmemh(bfile, badp);
    n_good = 0; while (n_good < 4096 && good[n_good] !== 8'hxx) n_good = n_good + 1;
    n_bad = 0;  while (n_bad < 4096 && badp[n_bad] !== 8'hxx) n_bad = n_bad + 1;
    $display("packet: %0d bytes (0x55, lengths, %0d instruction words, data, checksum)", n_good,
             {good[4], good[3], good[2], good[1]});
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    repeat (50) @(posedge clk);

    // ---- 1 + 2: junk, then a packet with a wrong checksum ----
    if (verbose) $display("      PC sends junk 00 aa 13, then the packet with a wrong checksum");
    pc_send(8'h00); pc_send(8'haa); pc_send(8'h13);
    iw0 = imem_writes;
    send_packet(0, n_bad);
    wait_got(1, 4000);
    if (n_got >= 1 && got[0] === "E")
      ok("junk bytes, then a packet with a wrong checksum: the board answers 'E'");
    else begin
      bad("a packet with a wrong checksum must be answered with 'E'");
      if (n_got == 0) $display("      no answer at all: PC = %h. Stuck waiting for a byte? (lost bytes: %0d)", dut.PC, overruns);
      else $display("      the board answered '%0s'", text(0, 4));
    end
    if (imem_writes - iw0 == {badp[4], badp[3], badp[2], badp[1]})
      ok("the bootloader stored every instruction word with sw (one imem write per word)");
    else begin
      bad("the bootloader must store each instruction word to imem exactly once, with sw");
      $display("      imem writes: %0d, instruction words in the packet: %0d", imem_writes - iw0,
               {badp[4], badp[3], badp[2], badp[1]});
    end
    repeat (300) @(posedge clk);
    if (exit_code == -1 && n_got == 1) ok("after 'E' the bad program did not run");
    else bad("after 'E' the bootloader must not jump into the program");

    // ---- 3: the good packet ----
    if (verbose) $display("      PC sends the good packet");
    n0 = n_got; ov0 = overruns;
    send_packet(1, n_good);
    wait_got(n0 + 9, 6000);
    if (n_got > n0 && got[n0 % 256] === "K") ok("the good packet is answered with 'K'");
    else begin
      bad("the good packet must be answered with 'K'");
      if (n_got == n0) $display("      no answer: PC = %h", dut.PC);
      else $display("      the board answered '%0s'", text(n0, 1));
      if (overruns > ov0)
        $display("      %0d bytes were LOST: a new byte arrived before the bootloader read the last one", overruns - ov0);
    end
    if (n_got >= n0 + 9 && got_is(n0 + 1, "Loaded!\n"))
      ok("then the loaded program runs and prints \"Loaded!\\n\" from its data part");
    else begin
      bad("after 'K' the program at 0x200 should print \"Loaded!\\n\" (its string comes from the data bytes)");
      $write("      received after 'K': \"");
      for (i = n0 + 1; i < n_got && i < n0 + 9; i = i + 1) $write("%c", got[i % 256]);
      $display("\"; PC = %h", dut.PC);
    end
    repeat (400) @(posedge clk);
    if (exit_code == 7) ok("and stores 7 to EXIT: the whole program arrived");
    else bad("the loaded program should end with EXIT = 7");
    if (overruns == 0) ok("no byte was lost (each byte was read before the next one arrived)");
    else bad("bytes were lost: the bootloader must read each byte within one frame");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end

  initial begin
    #(20_000_000);
    $display("FAIL  timeout: PC = %h (see .test/out/boot.dis for where that is)", dut.PC);
    $finish;
  end
endmodule
