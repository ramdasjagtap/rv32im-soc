// tb_uart.v - unit test for code/uart.v (step 8c: the CPU-facing UART registers)
//
//   module uart #(parameter CLKS_PER_BIT = 868)
//               (input clk, reset, sel, we, input [3:0] addr, input [31:0] wdata,
//                output reg [31:0] rdata, output tx, input rx);
//
//   addr 0x0  TXDATA  write: send wdata[7:0] if the transmitter is not busy   read: 0
//   addr 0x4  STATUS  read: bit 0 = tx_busy, bit 1 = rx_valid
//                     write: a 1 in bit 1 clears rx_valid
//   addr 0x8  RXDATA  read: the last byte received (bits 7:0)
//
// The testbench drives sel/we/addr/wdata like the SoC does for one store or load,
// decodes the tx pin like a PC terminal, and drives the rx pin like a PC sending.
// It uses your uart_tx.v and uart_rx.v inside uart.v. CLKS_PER_BIT = 16 here.
//
// Run:  make test-uart                         PASS / FAIL with what happened
//       make wave-uart                         also write tb_uart.vcd and open GTKWave
`timescale 1ns/1ps

module tb_uart;
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 10.0;

  reg         clk = 0, reset = 1;
  reg         sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        tx;
  reg         rx = 1;

  always #5 clk = ~clk;

  uart #(.CLKS_PER_BIT(CPB)) dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr),
                                 .wdata(wdata), .rdata(rdata), .tx(tx), .rx(rx));

  integer pass = 0, fail = 0;

  task ok(input [8*72-1:0] what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input [8*72-1:0] what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  // ---------------- the CPU side: one store, one load ----------------
  task store(input [3:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; addr = 4'hx; wdata = 32'hx;   // one cycle, like MEM
    end
  endtask
  task load(input [3:0] a, output [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 0; addr = a;
      #1 d = rdata;                                                // combinational read
      @(negedge clk); sel = 0; addr = 4'hx;
    end
  endtask

  // ---------------- the PC side: decode frames on tx ----------------
  reg [7:0] pc_got [0:63];
  integer   pc_n = 0, pc_bad = 0;
  always begin : pc_rx
    integer b;
    reg [7:0] d;
    @(negedge tx);
    #(BIT_NS / 2);
    if (tx !== 1'b0) pc_bad = pc_bad + 1;
    for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = tx; end
    #(BIT_NS);
    if (tx !== 1'b1) pc_bad = pc_bad + 1;
    pc_got[pc_n % 64] = d;
    pc_n = pc_n + 1;
  end

  // ---------------- the PC side: send a frame on rx ----------------
  task pc_send(input [7:0] d);
    integer b;
    begin
      rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin rx = d[b]; #(BIT_NS); end
      rx = 1; #(BIT_NS);
    end
  endtask

  reg [31:0] v;
  integer i, n0, saw_busy;

  initial begin
    if ($test$plusargs("vcd")) begin
      $dumpfile("tb_uart.vcd"); $dumpvars(0, tb_uart);
      $display("writing tb_uart.vcd (open it with: gtkwave tb_uart.vcd)");
    end
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    repeat (3) @(posedge clk);

    // ---- after reset ----
    load(4'h4, v);
    if (v === 32'h0) ok("after reset STATUS = 0 (tx idle, no byte waiting)");
    else bad("after reset STATUS must be 0");
    if (v !== 32'h0) $display("      STATUS = %h  (bit 0 tx_busy, bit 1 rx_valid)", v);
    if (tx === 1'b1) ok("the tx pin is 1 (idle)"); else bad("the tx pin must be 1 when idle");

    // ---- send one byte ----
    n0 = pc_n;
    store(4'h0, 32'h0000_0048);                    // 'H'
    load(4'h4, v);
    if (v[0] === 1'b1) ok("STATUS.tx_busy = 1 right after a write to TXDATA");
    else begin bad("STATUS.tx_busy must be 1 while the byte is being sent");
      $display("      STATUS = %h; is uart_tx's busy connected to bit 0?", v); end
    #(BIT_NS * 11);
    load(4'h4, v);
    if (v[0] === 1'b0) ok("STATUS.tx_busy = 0 again after the frame");
    else bad("STATUS.tx_busy is still 1 long after the frame ended");
    if (pc_n == n0 + 1 && pc_got[n0 % 64] === 8'h48 && pc_bad == 0) ok("the PC received 'H' (0x48) on the tx pin");
    else begin bad("the PC should have received exactly 'H' (0x48)");
      $display("      frames received: %0d, first = 0x%h, bad start/stop bits: %0d", pc_n - n0, pc_got[n0 % 64], pc_bad); end

    // ---- a write while busy is ignored ----
    n0 = pc_n;
    store(4'h0, 32'h0000_0041);                    // 'A'
    store(4'h0, 32'h0000_0042);                    // 'B' right away: transmitter busy
    #(BIT_NS * 24);
    if (pc_n == n0 + 1 && pc_got[n0 % 64] === 8'h41) ok("a write to TXDATA while busy is ignored ('A' sent, 'B' dropped)");
    else begin bad("a write to TXDATA while busy must be ignored");
      $display("      frames received: %0d, first = 0x%h (expected 1 frame, 0x41)", pc_n - n0, pc_got[n0 % 64]); end

    // ---- the way software does it: wait for tx_busy = 0, then write ----
    n0 = pc_n;
    for (i = 0; i < 5; i = i + 1) begin
      v = 1;
      while (v[0] === 1'b1) load(4'h4, v);
      store(4'h0, "Hello" >> (8 * (4 - i)));
    end
    #(BIT_NS * 12);
    if (pc_n == n0 + 5 && pc_got[(n0) % 64] === "H" && pc_got[(n0 + 1) % 64] === "e" && pc_got[(n0 + 2) % 64] === "l"
        && pc_got[(n0 + 3) % 64] === "l" && pc_got[(n0 + 4) % 64] === "o")
      ok("polling STATUS before each write: the PC received \"Hello\"");
    else begin bad("polling STATUS before each write should send \"Hello\"");
      $display("      frames received: %0d", pc_n - n0); end

    // ---- sel = 0: nothing happens ----
    n0 = pc_n;
    @(negedge clk); sel = 0; we = 1; addr = 4'h0; wdata = 32'h55;
    @(negedge clk); we = 0;
    #(BIT_NS * 12);
    if (pc_n == n0) ok("a store with sel = 0 does not send anything");
    else bad("a store with sel = 0 sent a byte: TXDATA must only react when sel = 1");

    // ---- receive one byte ----
    load(4'h4, v);
    if (v[1] === 1'b0) ok("STATUS.rx_valid = 0 before anything arrived");
    else bad("STATUS.rx_valid must be 0 before anything arrived");
    pc_send(8'h5A);
    repeat (4) @(posedge clk);
    load(4'h4, v);
    if (v[1] === 1'b1) ok("STATUS.rx_valid = 1 after a byte arrived");
    else begin bad("STATUS.rx_valid must be 1 after a byte arrived");
      $display("      STATUS = %h; is uart_rx's valid setting the rx_valid register?", v); end
    load(4'h8, v);
    if (v[7:0] === 8'h5A) ok("RXDATA = 0x5A, the byte the PC sent");
    else bad("RXDATA must be the received byte 0x5A");
    if (v[7:0] !== 8'h5A) $display("      RXDATA = %h", v);
    load(4'h8, v); load(4'h4, v);
    if (v[1] === 1'b1) ok("reading RXDATA does not clear rx_valid (no read side effects)");
    else bad("rx_valid must stay 1 after reads: only a write to STATUS clears it");

    // ---- clear rx_valid ----
    store(4'h4, 32'h0000_0001);                    // bit 1 = 0: must not clear
    load(4'h4, v);
    if (v[1] === 1'b1) ok("writing STATUS with bit 1 = 0 does not clear rx_valid");
    else bad("writing STATUS with bit 1 = 0 must not clear rx_valid");
    store(4'h4, 32'h0000_0002);                    // bit 1 = 1: clear
    load(4'h4, v);
    if (v[1] === 1'b0) ok("writing STATUS with bit 1 = 1 clears rx_valid");
    else bad("writing a 1 to STATUS bit 1 must clear rx_valid");

    // ---- the next byte sets it again ----
    pc_send(8'hC3);
    repeat (4) @(posedge clk);
    load(4'h4, v);
    begin : second
      reg [31:0] d2;
      load(4'h8, d2);
      if (v[1] === 1'b1 && d2[7:0] === 8'hC3) ok("a second byte sets rx_valid again, RXDATA = 0xC3");
      else begin bad("a second byte must set rx_valid again and show up in RXDATA");
        $display("      STATUS = %h, RXDATA = %h", v, d2); end
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end

  initial begin
    #(2_000_000);
    $display("FAIL  timeout (is STATUS.tx_busy stuck at 1?)");
    $finish;
  end
endmodule
