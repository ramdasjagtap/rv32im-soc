// tb_timer.v - unit test for code/timer.v (step 9d-1: mtime and mtimecmp)
//
//   module timer (input clk, reset, sel, we, input [3:0] addr, input [31:0] wdata,
//                 output reg [31:0] rdata, output irq);
//
//   addr 0x0  mtime[31:0]       read only: counts up by 1 every clock from reset
//   addr 0x4  mtime[63:32]      read only
//   addr 0x8  mtimecmp[31:0]    read/write
//   addr 0xC  mtimecmp[63:32]   read/write          reset value: all ones
//   irq = (mtime >= mtimecmp), compared as 64-bit numbers
//
// The testbench drives sel/we/addr/wdata like the SoC does for one store or load
// (exactly like tb_uart.v). The SoC will put the timer at 0x1000_2000.
//
// Run:  make test-timer       PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_timer;
  reg         clk = 0, reset = 1;
  reg         sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        irq;

  always #5 clk = ~clk;

  timer dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr),
            .wdata(wdata), .rdata(rdata), .irq(irq));

  integer pass = 0, fail = 0;
  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  task store(input [3:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; addr = 4'h0; wdata = 32'hx;
    end
  endtask
  task load(input [3:0] a, output [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 0; addr = a;
      #1 d = rdata;                                   // combinational read, like the UART
      @(negedge clk); sel = 0;
    end
  endtask
  task wait_cycles(input integer n); integer k; begin for (k = 0; k < n; k = k + 1) @(negedge clk); end endtask

  reg [31:0] a, b, c, t0;
  integer k, rise;

  initial begin
    repeat (3) @(negedge clk);
    reset = 0;

    // ---- 1. after reset ----
    load(4'h8, a); load(4'hC, b);
    if (a === 32'hFFFF_FFFF && b === 32'hFFFF_FFFF) ok("mtimecmp resets to all ones");
    else bad($sformatf("mtimecmp after reset = %h_%h, expected ffffffff_ffffffff", b, a));
    if (irq === 1'b0) ok("no interrupt after reset");
    else bad($sformatf("irq = %b after reset, expected 0 (mtimecmp all ones)", irq));
    load(4'h4, a);
    if (a === 32'h0) ok("mtime high half is 0 shortly after reset");
    else bad($sformatf("mtime[63:32] = %h, expected 0", a));

    // ---- 2. mtime counts every clock ----
    load(4'h0, a); load(4'h0, b);                     // two loads, 2 cycles apart
    if (b - a === 32'd2) ok("mtime counts one per clock (two reads 2 cycles apart differ by 2)");
    else bad($sformatf("two mtime reads 2 cycles apart: %0d and %0d, expected a difference of 2", a, b));
    load(4'h0, a); wait_cycles(10); load(4'h0, b);
    if (b - a === 32'd12) ok("mtime keeps counting with nothing selected (12 cycles)");
    else bad($sformatf("mtime moved by %0d over 12 cycles, expected 12", b - a));

    // ---- 3. mtimecmp is read/write, only with sel & we ----
    store(4'h8, 32'h1234_5678); store(4'hC, 32'h0000_00AB);
    load(4'h8, a); load(4'hC, b);
    if (a === 32'h1234_5678 && b === 32'h0000_00AB) ok("mtimecmp low and high halves read back");
    else bad($sformatf("mtimecmp = %h_%h, expected 000000ab_12345678", b, a));
    @(negedge clk); sel = 0; we = 1; addr = 4'h8; wdata = 32'h0;    // we without sel
    @(negedge clk); we = 0;
    @(negedge clk); sel = 1; we = 0; addr = 4'h8; wdata = 32'h0;    // sel without we
    @(negedge clk); sel = 0;
    load(4'h8, a);
    if (a === 32'h1234_5678) ok("no write without both sel and we");
    else bad($sformatf("mtimecmp low = %h after writes with sel=0 or we=0, expected 12345678", a));
    store(4'h0, 32'h0);                               // a write to mtime is ignored here
    load(4'h0, a);
    if (a > 32'd40) ok("mtime is not reset by a write to address 0 (read only)");
    else bad($sformatf("mtime = %0d after a write to address 0; mtime is read only", a));

    // ---- 4. the interrupt: a 64-bit comparison ----
    if (irq === 1'b0) ok("no interrupt while mtimecmp = 0xab_12345678 (far in the future)");
    else bad("irq = 1 although mtimecmp high half (0xab) > mtime high half (0): compare all 64 bits");
    store(4'hC, 32'h1); store(4'h8, 32'h0);           // mtimecmp = 1_00000000: still the future
    if (irq === 1'b0) ok("no interrupt for mtimecmp = 0x1_00000000 (low half 0 is not enough)");
    else bad("irq = 1 for mtimecmp = 0x1_00000000: the high halves must be compared too");

    // set an alarm 30 cycles ahead: high half first, then low half
    load(4'h0, t0);
    store(4'hC, 32'h0); store(4'h8, t0 + 32'd30);
    if (irq === 1'b0) ok("alarm set 30 cycles ahead: no interrupt yet");
    else bad("irq = 1 right after setting an alarm 30 cycles ahead");
    rise = -1;
    @(negedge clk); sel = 1; we = 0; addr = 4'h0;    // watch mtime while waiting
    for (k = 0; k < 60 && rise < 0; k = k + 1) begin
      #1 if (irq === 1'b1) begin rise = k; a = rdata; end
      @(negedge clk);
    end
    sel = 0;
    if (rise >= 0) ok($sformatf("irq rises when mtime reaches mtimecmp (after %0d cycles)", rise));
    else bad("irq never rose within 60 cycles of an alarm set 30 cycles ahead");
    if (rise >= 0 && a === t0 + 32'd30) ok("irq rises in exactly the cycle when mtime == mtimecmp");
    else if (rise >= 0) bad($sformatf("irq rose when mtime = %0d, mtimecmp = %0d: use >=, not >", a, t0 + 30));

    wait_cycles(20);
    if (irq === 1'b1) ok("irq stays high while mtime >= mtimecmp (a level, not a pulse)");
    else bad("irq went low again by itself; it must stay high until mtimecmp is moved");

    load(4'h0, t0);
    store(4'h8, t0 + 32'd1000);                       // the handler moves the alarm
    if (irq === 1'b0) ok("writing a later mtimecmp clears the interrupt");
    else bad("irq still 1 after mtimecmp was moved 1000 cycles ahead");

    store(4'h8, 32'h0);                               // an alarm in the past fires at once
    if (irq === 1'b1) ok("an alarm in the past (mtimecmp = 0) fires at once");
    else bad("irq = 0 with mtimecmp = 0 < mtime");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end

  initial begin #200000; $display("FAIL  timeout"); $finish; end
endmodule
