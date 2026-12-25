// tb_adc.v - unit test for code/adc.v, the block that reads the XADC (step 16a-1)
//
//   module adc (input clk, reset, sel, we, input [5:0] addr, input [31:0] wdata,
//               output reg [31:0] rdata, output irq,
//               input eoc, input [4:0] channel, output reg den, output reg [6:0] daddr,
//               input drdy, input [15:0] dout);
//
//   addr 0x00         STATUS  bit 0 NEW: a new A0 sample. Write 1 to clear; a new sample wins
//   addr 0x04         IRQ_EN  bit 0: irq = NEW & IRQ_EN
//   addr 0x10 .. 0x24 A0..A5  the newest 12-bit value of each pin
//   addr 0x28         TEMP    the newest 12-bit value of the chip temperature
//
// A small stand-in plays the XADC: it converts one channel after the other, pulses eoc, and
// MOVES ON to the next channel number before the answer (drdy) comes. dout is only right while
// drdy = 1, and its lowest 4 bits are always rubbish.
//
// Run:  make test-adc        (ARGS=+verbose: every read of the stand-in)
`timescale 1ns/1ps

module tb_adc;
  localparam STATUS = 6'h00, IRQ_EN = 6'h04, A0 = 6'h10, TEMP = 6'h28;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [5:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        irq, den;
  wire [6:0]  daddr;
  reg         eoc = 0, drdy = 0;
  reg  [4:0]  channel = 0;
  reg  [15:0] dout = 16'hDEAD;

  always #10 clk = ~clk;                       // 50 MHz

  adc dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata), .rdata(rdata), .irq(irq),
          .eoc(eoc), .channel(channel), .den(den), .daddr(daddr), .drdy(drdy), .dout(dout));

  integer pass = 0, fail = 0, verbose = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask
  task store(input s, input [5:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = s; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; wdata = 32'hFFFF_FFFF;
    end
  endtask
  reg [31:0] v;
  task load(input [5:0] a);
    begin @(negedge clk); sel = 1; we = 0; addr = a; #1 v = rdata; @(negedge clk); sel = 0; end
  endtask

  // ---------------- the stand-in for the XADC ----------------
  reg [11:0] pin [0:31];                       // the value at each channel
  integer    n_den = 0, n_wrong = 0;
  reg [6:0]  last_daddr = 0;
  always @(posedge clk) if (!reset && den !== 1'b0) begin n_den = n_den + 1; last_daddr = daddr; end

  // one conversion of channel ch, then the channel number becomes nxt, then the answer.
  // clr = 1: the program clears NEW in the very clock in which the answer comes
  integer n_old;
  reg     asked;
  task convert(input [4:0] ch, input [4:0] nxt, input clr);
    begin
      n_old = n_den;
      @(negedge clk); channel = ch; eoc = 1;
      @(negedge clk); eoc = 0;
      @(negedge clk); channel = nxt;           // the converter has moved on
      repeat (3) @(negedge clk);
      asked = (n_den != n_old);
      if (asked) begin
        drdy = 1; dout = {pin[last_daddr[4:0]], 4'hB};
        if (clr) begin sel = 1; we = 1; addr = STATUS; wdata = 1; end
        if (verbose) $display("      read of register %h: %h, channel is now %0d", last_daddr, dout, channel);
      end
      @(negedge clk); drdy = 0; dout = 16'hDEAD; sel = 0; we = 0;
      repeat (2) @(negedge clk);
    end
  endtask

  reg [4:0] ch_of [0:6];
  integer   i, k, bad;
  reg       ok_den, ok_addr;
  initial begin
    verbose = $test$plusargs("verbose");
    ch_of[0] = 17; ch_of[1] = 25; ch_of[2] = 22; ch_of[3] = 31; ch_of[4] = 21; ch_of[5] = 29; ch_of[6] = 0;
    for (i = 0; i < 32; i = i + 1) pin[i] = 12'h800 + 12'h025 * i;
    repeat (3) @(negedge clk); reset = 0;

    // 1. after reset
    bad = 0;
    for (i = 0; i < 7; i = i + 1) begin load(A0 + 4 * i); if (v !== 0) bad = bad + 1; end
    load(STATUS); if (v !== 0) bad = bad + 1;
    load(IRQ_EN); if (v !== 0) bad = bad + 1;
    check(bad == 0 && irq === 0 && n_den == 0, "after reset every register reads 0, irq = 0, den = 0");

    // 2. asking
    convert(17, 25, 0);
    check(asked, "eoc of channel 17 (A0): den goes to 1");
    check(n_den == 1, "den is 1 for exactly one clock");
    check(last_daddr === 7'd17, "daddr = the channel number, 17");
    if (last_daddr !== 7'd17) $display("      daddr was %0d while den = 1", last_daddr);

    // 3. the value
    load(A0);
    check(v === {20'b0, pin[17]}, "A0 holds the top 12 bits of dout");
    if (v !== {20'b0, pin[17]}) $display("      A0 = %h, expected %h (dout was %h)", v, pin[17], {pin[17], 4'hB});
    load(A0 + 4);
    check(v === 0, "A1 is still 0: the answer belongs to channel 17, though the XADC is at 25 by now");

    // 4. NEW and irq
    load(STATUS); check(v === 1, "STATUS: NEW = 1 after an A0 sample");
    check(irq === 0, "no irq while IRQ_EN = 0");
    store(1, IRQ_EN, 1); load(IRQ_EN);
    check(v === 1 && irq === 1, "IRQ_EN = 1: irq follows NEW");
    store(1, STATUS, 0); load(STATUS); check(v === 1, "writing 0 to STATUS changes nothing");
    store(0, STATUS, 1); load(STATUS); check(v === 1, "a store to another device (sel = 0) changes nothing");
    store(1, STATUS, 1); load(STATUS); check(v === 0 && irq === 0, "writing 1 to STATUS clears NEW, and irq goes to 0");
    store(1, A0, 32'h123); load(A0); check(v === {20'b0, pin[17]}, "a store to A0 changes nothing: it is read-only");

    // 5. the whole sequence, twice, with new values: each register its own channel
    for (k = 0; k < 2; k = k + 1) begin
      for (i = 0; i < 32; i = i + 1) pin[i] = 12'h400 * k + 12'h01B * i + 12'h007;
      for (i = 0; i < 7; i = i + 1) convert(ch_of[i], ch_of[(i + 1) % 7], 0);
    end
    bad = 0;
    for (i = 0; i < 7; i = i + 1) begin
      load(A0 + 4 * i);
      if (v !== {20'b0, pin[ch_of[i]]}) begin
        bad = bad + 1;
        $display("      offset %h (channel %0d) = %h, expected %h", A0 + 4 * i, ch_of[i], v, pin[ch_of[i]]);
      end
    end
    check(bad == 0, "after two rounds A0..A5 and TEMP each hold the newest value of their own channel");

    // 6. only A0 makes NEW
    store(1, STATUS, 1);
    for (i = 1; i < 7; i = i + 1) convert(ch_of[i], ch_of[(i + 1) % 7], 0);
    load(STATUS); check(v === 0, "samples of A1..A5 and TEMP do not set NEW");

    // 7. a channel that is not ours (8 = calibration)
    n_old = n_den; convert(8, 17, 0);
    check(!asked, "eoc of channel 8 (calibration, not ours): den stays 0");
    bad = 0;
    for (i = 0; i < 7; i = i + 1) begin load(A0 + 4 * i); if (v !== {20'b0, pin[ch_of[i]]}) bad = bad + 1; end
    check(bad == 0, "and no register changes");

    // 8. set wins over clear
    convert(17, 25, 0); convert(17, 25, 1); load(STATUS);
    check(v === 1, "a new sample in the same clock as the clear: NEW stays 1, no sample is lost");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
