// tb_intc.v - unit test for code/intc.v, the interrupt controller (step 13b-1)
//
//   module intc (input clk, reset, sel, we, input [3:0] addr, input [31:0] wdata,
//                output reg [31:0] rdata, input [31:0] src, output irq);
//
//   src[n]: the request wire of device n. 1 UART, 2 GPIO, 3 SPI, 4 I2C, ... src[0] is always 0
//   addr 0x0  PENDING  read: src, the raw wires
//   addr 0x4  ENABLE   read and write: bit n = 1, source n may interrupt. After reset 6 (UART, GPIO)
//   addr 0x8  CLAIM    read: the lowest number that is pending and enabled, 0 = nobody
//   irq = 1 while any source is pending and enabled. The block stores no events.
//
// Run:  make test-intc        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_intc;
  localparam PENDING = 4'h0, ENABLE = 4'h4, CLAIM = 4'h8;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  reg  [31:0] src;                             // unknown before reset, like the devices' registers
  wire [31:0] rdata;
  wire        irq;

  always #10 clk = ~clk;                       // 50 MHz

  intc dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata), .rdata(rdata),
           .src(src), .irq(irq));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask

  // one store / one load, one clock cycle each. s = 0: the store is for another device
  task store(input s, input [3:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = s; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; wdata = 32'hFFFF_FFFF;
    end
  endtask
  reg [31:0] v;
  task load(input [3:0] a);
    begin @(negedge clk); sel = 1; we = 0; addr = a; #1 v = rdata; @(negedge clk); sel = 0; end
  endtask

  function [31:0] lowest(input [31:0] x);      // the expected CLAIM, written another way
    integer k;
    begin
      lowest = 0; k = 1;
      while (k < 32 && lowest == 0) begin if (x[k]) lowest = k; k = k + 1; end
    end
  endfunction

  integer i, bad_claim, bad_irq, bad_pend;
  reg [31:0] en, first;
  initial begin
    $display("");
    repeat (2) @(negedge clk); src = 0; @(negedge clk); reset = 0;
    load(ENABLE);  check(v === 32'h6, $sformatf("after reset: ENABLE = 6, UART and GPIO on (got %h)", v));
    load(CLAIM);   check(v === 0 && irq === 0, $sformatf("nobody asks: CLAIM = 0, irq = 0 (got %h, irq %b)", v, irq));

    // --- the two old sources work without touching ENABLE
    src = 32'h2; load(CLAIM); check(v === 1 && irq === 1, $sformatf("UART asks: CLAIM = 1, irq = 1 (got %h, irq %b)", v, irq));
    src = 32'h4; load(CLAIM); check(v === 2 && irq === 1, $sformatf("GPIO asks: CLAIM = 2, irq = 1 (got %h, irq %b)", v, irq));
    src = 0;     load(CLAIM); check(v === 0 && irq === 0, "the device was cleared: CLAIM = 0, irq = 0 (nothing is stored)");

    // --- raised but disabled
    src = 32'h10; load(PENDING);
    check(v === 32'h10, $sformatf("I2C asks, not enabled: PENDING shows it (got %h, want 10)", v));
    load(CLAIM); check(v === 0 && irq === 0, $sformatf("... but CLAIM = 0 and irq = 0 (got %h, irq %b)", v, irq));
    store(0, ENABLE, 32'h1E); load(ENABLE); check(v === 32'h6, "a write to ENABLE with sel = 0 changes nothing");
    store(1, PENDING, 32'h1E); store(1, CLAIM, 32'h1E); load(ENABLE);
    check(v === 32'h6, $sformatf("a write to PENDING or CLAIM does not change ENABLE (got %h)", v));
    store(1, ENABLE, 32'h1E); check(irq === 1, "enable it while it asks: irq rises at once");
    load(ENABLE); check(v === 32'h1E, $sformatf("ENABLE reads back (got %h, want 1e)", v));
    load(CLAIM);  check(v === 4, $sformatf("... and CLAIM = 4 (got %0d)", v));

    // --- two and more at the same time: the lowest number first
    src = 32'h14; load(CLAIM); first = v; src = 32'h10; load(CLAIM);
    check(first === 2 && v === 4, $sformatf("GPIO and I2C together: CLAIM = 2, and after the GPIO is cleared 4 (got %0d, %0d)", first, v));
    src = 32'h1E; load(CLAIM); check(v === 1, $sformatf("all four ask: the UART is first (got %0d)", v));
    store(1, ENABLE, 32'h1C); load(CLAIM);
    check(v === 2, $sformatf("the UART switched off: CLAIM = 2, a disabled source does not win (got %0d)", v));
    load(PENDING); check(v === 32'h1E, $sformatf("PENDING still shows all four (got %h)", v));

    // --- every number, also the highest
    store(1, ENABLE, 32'hFFFF_FFFE); bad_claim = 0; bad_irq = 0;
    for (i = 1; i < 32; i = i + 1) begin
      src = 32'h1 << i; load(CLAIM);
      if (v !== i) begin bad_claim = bad_claim + 1; if (bad_claim == 1) $display("      source %0d: CLAIM = %0d", i, v); end
      if (irq !== 1'b1) bad_irq = bad_irq + 1;
    end
    check(bad_claim == 0, $sformatf("each source 1..31 alone: CLAIM is its number (%0d wrong)", bad_claim));
    check(bad_irq == 0, $sformatf("each source 1..31 alone: irq = 1 (%0d wrong)", bad_irq));

    // --- random requests and enables
    bad_claim = 0; bad_irq = 0; bad_pend = 0;
    for (i = 0; i < 1000; i = i + 1) begin
      en = $random & $random & 32'hFFFF_FFFE; store(1, ENABLE, en); src = $random & $random & 32'hFFFF_FFFE;
      load(CLAIM);   if (v !== lowest(src & en)) bad_claim = bad_claim + 1;
      if (irq !== ((src & en) != 0)) bad_irq = bad_irq + 1;
      load(PENDING); if (v !== src) bad_pend = bad_pend + 1;
    end
    check(bad_claim == 0, $sformatf("1000 random cases: CLAIM (%0d wrong)", bad_claim));
    check(bad_irq == 0 && bad_pend == 0, $sformatf("1000 random cases: irq (%0d wrong), PENDING (%0d wrong)", bad_irq, bad_pend));

    src = 0; reset = 1; repeat (2) @(negedge clk); reset = 0; load(ENABLE);
    check(v === 32'h6, $sformatf("reset brings ENABLE back to 6 (got %h)", v));
    load(4'hC); check(v === 0, "the unused address 0xC reads 0");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end
  initial begin #5_000_000; $display("FAIL  timeout"); $finish; end
endmodule
