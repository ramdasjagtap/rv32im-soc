// tb_spi_irq.v - unit test for the done interrupt of code/spi.v (step 13a-2)
//
//   new port:   output irq
//   new bits:   addr 0x4  STATUS  bit 1 DONE  read: a transfer has ended. Write 1 to clear
//               addr 0x8  CTRL    bit 2 IE    read and write: 1 = tell the CPU when a transfer ends
//   irq = DONE and IE. A new transfer clears DONE. If a clear and the end of a transfer fall
//   into the same clock, DONE stays 1 (set wins).
//
// The transfers themselves are tested in tb_spi.v. Here MISO is wired to MOSI.
// Run:  make test-spi-irq        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_spi_irq;
  localparam DATA = 4'h0, STATUS = 4'h4, CTRL = 4'h8, CS = 4'hC;
  localparam BUSY = 1, DONE = 2, IE = 4;
  localparam DIV = 32'h0000_0200;              // div = 2: 3 clocks per half bit
  localparam LEN = 48;                         // 16 edges * 3 clocks

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        sclk, mosi, cs_n, irq;

  always #10 clk = ~clk;                       // 50 MHz

  spi dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata), .rdata(rdata),
          .sclk(sclk), .mosi(mosi), .cs_n(cs_n), .miso(mosi), .irq(irq));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask

  integer rises = 0;                           // how often irq went 0 -> 1
  reg     irq_d = 0;
  always @(negedge clk) begin
    if (irq === 1'b1 && irq_d === 1'b0) rises = rises + 1;
    irq_d = irq;
  end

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
  integer polls;
  task wait_idle;
    begin
      polls = 0; load(STATUS);
      while (v[0] !== 1'b0 && polls < 2000) begin polls = polls + 1; load(STATUS); end
    end
  endtask
  task xfer(input [7:0] b); begin store(1, DATA, b); wait_idle; end endtask
  task clear; begin store(1, STATUS, DONE); @(negedge clk); end endtask

  integer k, len, m;
  initial begin
    $display("");
    repeat (3) @(negedge clk); reset = 0; repeat (20) @(negedge clk);
    load(STATUS); check(v === 0 && irq === 0, $sformatf("after reset, nothing sent yet: STATUS = 0, irq = 0 (got %h, irq %b)", v, irq));
    load(CTRL);   check(v === 32'h1800, $sformatf("after reset: CTRL = 1800, IE = 0 (got %h)", v));

    // --- IE = 0: remembered, but silent
    store(1, CTRL, DIV);
    store(1, DATA, 8'h5A); load(STATUS);
    check(v === BUSY, $sformatf("while a byte runs: BUSY = 1, DONE = 0 (STATUS = %h)", v));
    wait_idle;
    check(v === DONE, $sformatf("IE = 0, the byte ended: DONE = 1, BUSY = 0 (STATUS = %h, want 2)", v));
    check(irq === 0 && rises == 0, "IE = 0: irq stays 0");
    load(DATA); check(v === 32'h5A, $sformatf("the byte came back (got %h, want 5a)", v));
    load(STATUS); check(v === DONE, "reading DATA and STATUS does not clear DONE");
    store(1, DATA, 8'h11); load(STATUS);
    check(v === BUSY, $sformatf("a new byte clears the old DONE (STATUS = %h, want 1)", v));
    wait_idle;

    // --- the clear
    store(0, STATUS, DONE); load(STATUS); check(v === DONE, "a clear with sel = 0 is for another device: DONE stays 1");
    store(1, CS, DONE); load(STATUS); check(v === DONE, "a write to CS does not clear DONE");
    store(1, STATUS, BUSY); load(STATUS); check(v === DONE, "writing 0 to the DONE bit does not clear it");
    store(1, CTRL, DIV | IE); load(CTRL);
    check(v === (DIV | IE), $sformatf("CTRL reads back with IE in bit 2 (got %h, want %h)", v, DIV | IE));
    check(irq === 1, "IE = 1 while DONE = 1: irq rises");
    clear; load(STATUS);
    check(v === 0 && irq === 0, $sformatf("writing 1 to DONE clears it (STATUS = %h, irq %b)", v, irq));
    load(CTRL); check(v === (DIV | IE), "the clear does not change CTRL");
    store(1, CTRL, DIV | IE | 3); load(CTRL);
    check(v === (DIV | IE | 3), $sformatf("CPOL, CPHA and IE do not disturb each other (got %h, want %h)", v, DIV | IE | 3));
    store(1, CTRL, DIV | IE);

    // --- IE = 1: exactly one interrupt per byte
    @(negedge clk); rises = 0; repeat (300) @(negedge clk);
    check(rises == 0 && irq === 0, "idle after the clear: irq stays 0 for 300 clocks");
    store(1, DATA, 8'hA5); len = 0;            // the store's own edge has passed
    while (irq !== 1'b1 && len < 2000) begin @(negedge clk); len = len + 1; end
    check(len == LEN, $sformatf("irq rises at the last SCLK edge, %0d clocks after the store (got %0d)", LEN, len));
    load(STATUS); check(v === DONE, $sformatf("at that moment BUSY is 0 (STATUS = %h, want 2)", v));
    load(DATA);   check(v === 32'hA5, $sformatf("... and the byte is complete (got %h, want a5)", v));
    repeat (100) @(negedge clk); check(irq === 1 && rises == 1, "irq stays 1 until it is cleared");
    clear;
    for (m = 0; m < 4; m = m + 1) begin
      store(1, CTRL, DIV | IE | m); @(negedge clk); rises = 0;
      for (k = 0; k < 5; k = k + 1) begin xfer(8'h30 + k); clear; end
      check(rises == 5, $sformatf("mode %0d: 5 bytes, 5 interrupts (got %0d)", m, rises));
    end
    store(1, CTRL, DIV | IE);

    // --- set wins over clear
    store(1, DATA, 8'hC3); repeat (LEN - 1) @(negedge clk);   // the next clock edge sets DONE
    sel = 1; we = 1; addr = STATUS; wdata = DONE; @(negedge clk); sel = 0; we = 0;
    check(irq === 1, "clear in the same clock in which DONE is set: DONE = 1, set wins");
    repeat (20) @(negedge clk); check(irq === 1, "... and it is not lost afterwards");
    store(1, DATA, 8'hC3); repeat (LEN) @(negedge clk);       // DONE is 1 now: this edge only clears
    sel = 1; we = 1; addr = STATUS; wdata = DONE; @(negedge clk); sel = 0; we = 0;
    check(irq === 0, "clear one clock later: DONE = 0");

    // --- a store to DATA while BUSY is ignored: still only one DONE
    @(negedge clk); rises = 0;
    store(1, DATA, 8'h0F); repeat (10) @(negedge clk); store(1, DATA, 8'hF0); wait_idle; repeat (100) @(negedge clk);
    check(rises == 1, $sformatf("a store to DATA while BUSY is ignored: one interrupt (got %0d)", rises));

    // --- off again, and reset
    clear; store(1, CTRL, DIV); xfer(8'h77);
    check(irq === 0 && v === DONE, $sformatf("IE = 0 again: silent, DONE = 1 (STATUS = %h)", v));
    store(1, CTRL, DIV | IE); reset = 1; repeat (2) @(negedge clk); reset = 0; @(negedge clk);
    load(STATUS); k = (v === 0); load(CTRL);
    check(k == 1 && v === 32'h1800 && irq === 0, "reset clears IE and DONE");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end
  initial begin #5_000_000; $display("FAIL  timeout"); $finish; end
endmodule
