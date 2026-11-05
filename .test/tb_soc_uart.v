// tb_soc_uart.v - the whole soc with YOUR uart inside (step 8c)
//
//   module soc #(parameter CLKS_PER_BIT = 868)
//              (input clk, reset, output io_we, output [31:0] io_addr, io_wdata,
//               input [31:0] io_rdata, output uart_tx, input uart_rx);
//
// The program .test/uart/hi.S runs on the soc. It prints "Hi\n" through the uart,
// then echoes 3 letters from the PC in uppercase, then stores to EXIT.
// This testbench is the PC on the uart pins, and the EXIT device on io_*.
//
// Checks: "Hi\n" arrives on uart_tx; 'a' sent EARLY (while the CPU is still
// printing) is kept by rx_valid until the program asks for it; "abc" comes back
// as "ABC"; the program reaches EXIT; no uart store leaks out on io_we.
//
// Run:  make test-soc-uart                     (builds hi.S, then runs this)
//       make test-soc-uart ARGS=+verbose       every uart store and every byte, with the cycle
//       make wave-soc-uart                     also write tb_soc_uart.vcd and open GTKWave
`timescale 1ns/1ps

module tb_soc_uart;
  localparam integer CPB = 16;                   // fast baud for simulation
  localparam real    BIT_NS = CPB * 10.0;

  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'h0;
  wire        uart_tx;
  reg         uart_rx = 1;

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                  .io_wdata(io_wdata), .io_rdata(io_rdata),
                                  .uart_tx(uart_tx), .uart_rx(uart_rx));

  integer pass = 0, fail = 0, verbose = 0, cycles = 0;
  always @(posedge clk) if (!reset) cycles <= cycles + 1;

  // ---------------- the PC: decode frames on uart_tx ----------------
  reg [7:0] got [0:63];
  integer   n_got = 0, bad_frames = 0;
  always begin : pc_rx
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    if (!reset) begin
      #(BIT_NS / 2);
      if (uart_tx !== 1'b0) bad_frames = bad_frames + 1;
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);
      if (uart_tx !== 1'b1) bad_frames = bad_frames + 1;
      got[n_got % 64] = d;
      n_got = n_got + 1;
      if (verbose) begin
        if (d == 8'h0a) $display("      cycle %6d  PC received 0x%h '\\n'", cycles, d);
        else            $display("      cycle %6d  PC received 0x%h '%c'", cycles, d, d);
      end
    end
  end

  // ---------------- the PC: send a frame on uart_rx ----------------
  task pc_send(input [7:0] d);
    integer b;
    begin
      if (verbose) $display("      cycle %6d  PC sends    0x%h '%c'", cycles, d, d);
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask

  // ---------------- the EXIT device on io_*, and leak detection ----------------
  integer exit_code = -1, exit_cycle = 0, n_uart_st = 0, n_leak = 0, n_other_io = 0;
  reg [31:0] leak_addr = 0;
  always @(posedge clk) if (!reset) begin
    // every store the CPU makes to the uart page (seen on the cpu's bus)
    if (u_soc.MemWrite && u_soc.ALUResult[31:12] == 20'h10001) begin
      n_uart_st = n_uart_st + 1;
      if (verbose) $display("      cycle %6d  store %h -> %s", cycles, u_soc.WriteData,
                            u_soc.ALUResult[3:0] == 4'h0 ? "TXDATA" :
                            u_soc.ALUResult[3:0] == 4'h4 ? "STATUS" : "uart ?");
    end
    if (io_we) begin
      if (io_addr[31:12] == 20'h10001) begin
        if (n_leak == 0) leak_addr = io_addr;
        n_leak = n_leak + 1;
      end else if (io_addr == 32'h1000_0004) begin exit_code = io_wdata; exit_cycle = cycles; end
      else n_other_io = n_other_io + 1;
    end
  end

  // where the program is, for the timeout message
  reg [31:0] pc_putc = 32'hx, pc_getc = 32'hx, pc_echo = 32'hx, pc_waittx = 32'hx, pc_done = 32'hx;
  function [8*24-1:0] where(input [31:0] pc);
    if      (pc >= pc_getc && pc < pc_getc + 28)  where = "in getc (polling rx)";
    else if (pc >= pc_putc && pc < pc_putc + 20)  where = "in putc (polling tx)";
    else if (pc >= pc_waittx && pc < pc_waittx + 16) where = "in waittx";
    else if (pc == pc_done)                       where = "at done";
    else                                          where = "in main";
  endfunction

  function [8*40-1:0] show3(input integer first);
    integer k;
    begin
      show3 = "";
      for (k = 0; k < 3 && first + k < n_got; k = k + 1)
        show3 = {show3, (got[(first + k) % 64] == 8'h0a) ? "\\n" : {got[(first + k) % 64]}};
    end
  endfunction

  integer i, max_cycles = 200000;
  reg [8*256-1:0] hexfile;

  initial begin
    verbose = $test$plusargs("verbose");
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_uart.vvp +hex=hi.hex [+putc=..] [+getc=..]   (make test-soc-uart does this)");
      $finish;
    end
    void'($value$plusargs("putc=%h", pc_putc));
    void'($value$plusargs("getc=%h", pc_getc));
    void'($value$plusargs("echo=%h", pc_echo));
    void'($value$plusargs("waittx=%h", pc_waittx));
    void'($value$plusargs("done=%h", pc_done));
    if ($test$plusargs("vcd")) begin
      $dumpfile("tb_soc_uart.vcd"); $dumpvars(0, tb_soc_uart);
      $display("writing tb_soc_uart.vcd (open it with: gtkwave tb_soc_uart.vcd)");
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;

    // 'a' arrives EARLY: the CPU is busy printing "Hi\n" and will ask for it much later
    repeat (20) @(posedge clk);
    pc_send("a");

    // wait for "Hi\n" + 'A', then send 'b', wait for 'B', send 'c'
    fork : run
      begin                                      // the PC types the next letter after each echo
        wait (n_got >= 4); pc_send("b");
        wait (n_got >= 5); pc_send("c");
      end
      begin wait (exit_code != -1); disable run; end
      begin wait (cycles >= max_cycles); disable run; end
    join
    repeat (12 * CPB) @(posedge clk);            // let a frame still on the wire finish

    $display("");
    // ---- 1. "Hi\n" ----
    if (n_got >= 3 && got[0] === "H" && got[1] === "i" && got[2] === 8'h0a && bad_frames == 0)
      begin pass = pass + 1; $display("PASS  the PC received \"Hi\\n\" on uart_tx"); end
    else begin
      fail = fail + 1;
      $display("FAIL  the PC should receive \"Hi\\n\" on uart_tx");
      $display("      received %0d bytes: \"%0s\"...  bad start/stop bits: %0d", n_got, show3(0), bad_frames);
      $display("      stores to the uart page made by the CPU: %0d", n_uart_st);
      if (n_got == 0 && n_uart_st == 0)
        $display("      the CPU never stored to 0x1000_1xxx: is it stuck? PC = %h (%0s)", u_soc.PC, where(u_soc.PC));
      else if (n_got == 0)
        $display("      the CPU stored to TXDATA but uart_tx never moved: check sel (is_uart), we, addr and the uart_tx pin");
      else if (n_got < 3 || got[1] !== "i")
        $display("      some bytes were dropped: putc reads STATUS first; is ReadData taking uart rdata for is_uart?");
    end

    // ---- 2. the early 'a', and the echo ----
    if (n_got >= 6 && got[3] === "A" && got[4] === "B" && got[5] === "C")
      begin pass = pass + 1; $display("PASS  \"abc\" came back as \"ABC\" ('a' was sent early and waited in rx_valid)"); end
    else begin
      fail = fail + 1;
      $display("FAIL  \"abc\" sent by the PC should come back as \"ABC\"");
      $display("      received after \"Hi\\n\": \"%0s\"", show3(3));
      if (n_got == 3)
        $display("      nothing came back. PC = %h (%0s); getc waits for STATUS bit 1: is uart rdata reaching ReadData?",
                 u_soc.PC, where(u_soc.PC));
    end

    // ---- 3. EXIT ----
    if (exit_code == 0) begin pass = pass + 1; $display("PASS  the program reached EXIT (%0d cycles)", exit_cycle); end
    else begin
      fail = fail + 1;
      $display("FAIL  the program did not reach EXIT within %0d cycles: PC = %h (%0s)", cycles, u_soc.PC, where(u_soc.PC));
    end

    // ---- 4. decode: uart stores must not come out on io_we ----
    if (n_leak == 0 && n_other_io == 0) begin pass = pass + 1; $display("PASS  no uart store leaked out on io_we (is_io excludes the uart page)"); end
    else begin
      fail = fail + 1;
      if (n_leak) $display("FAIL  %0d uart stores also came out on io_we (first: %h): io_we must use is_io, which excludes the uart", n_leak, leak_addr);
      if (n_other_io) $display("FAIL  %0d unexpected stores on io_we (the program only writes EXIT there)", n_other_io);
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
