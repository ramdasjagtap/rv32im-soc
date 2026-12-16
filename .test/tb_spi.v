// tb_spi.v - unit test for code/spi.v, the SPI master (step 11a)
//
//   module spi (input clk, reset, sel, we, input [3:0] addr, input [31:0] wdata,
//               output reg [31:0] rdata, output sclk, mosi, cs_n, input miso);
//
//   addr 0x0  DATA    write: start a transfer that sends wdata[7:0] (ignored while BUSY)
//                     read:  the byte received in the last transfer
//   addr 0x4  STATUS  bit 0 BUSY: 1 from the write to DATA until the 16th SCLK edge
//   addr 0x8  CTRL    bit 0 CPHA, bit 1 CPOL, bits 15:8 DIV        reset: mode 0, DIV = 24
//                     every SCLK edge comes DIV+1 clock cycles after the one before,
//                     so SCLK = clk / (2 * (DIV + 1))  (DIV = 24: 1 MHz at 50 MHz)
//   addr 0xC  CS      bit 0 = the cs_n pin, 0 = device selected               reset: 1
//
//   one transfer = 8 bits, MSB first, 16 SCLK edges. SCLK rests at CPOL.
//   CPHA = 0: bit 7 is on MOSI before the first edge; sample MISO on the 1st, 3rd, ... edge
//             (leading edges), change MOSI on the 2nd, 4th, ... (trailing edges)
//   CPHA = 1: change MOSI on the leading edges, sample MISO on the trailing edges
//
// The testbench is the SPI device: a model that runs in any of the 4 modes, sends a list of
// bytes on MISO (8 ns after its shift edge, like a real chip) and records what it receives on
// MOSI. It also checks the master's timing: MOSI must be stable for at least one clock cycle
// before and after every edge where the device samples it, SCLK must rest at CPOL, and every
// byte must take exactly 16 edges, each DIV+1 cycles after the previous one.
//
// Run:  make test-spi        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_spi;
  reg         clk = 0, reset = 1;
  reg         sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        sclk, mosi, cs_n, miso;

  always #5 clk = ~clk;

  spi dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata),
          .rdata(rdata), .sclk(sclk), .mosi(mosi), .cs_n(cs_n), .miso(miso));

  integer pass = 0, fail = 0;
  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  // ---------------- the SPI device model ----------------
  reg  [1:0]  mode = 0;                 // the device's mode: {CPOL, CPHA}
  reg  [7:0]  dev_tx [0:31];            // bytes the device sends, one per transfer
  reg  [7:0]  dev_rx [0:31];            // bytes the device received
  integer     n_tx = 0, n_rx = 0;       // byte counters (not reset by CS)
  integer     k = 0;                    // edge number inside the current byte, 0..15
  integer     edges = 0;                // SCLK edges while selected
  reg  [7:0]  out_b, in_b;
  reg         miso_r = 1;
  integer     idle_err = 0, setup_err = 0, hold_err = 0;
  realtime    t_mosi = 0, t_sample = -100;

  assign miso = cs_n ? 1'b1 : miso_r;   // a real chip lets DO float; the pin reads 1

  always @(mosi) begin
    t_mosi = $realtime;
    if (!cs_n && $realtime - t_sample < 9.9) hold_err = hold_err + 1;
  end

  always @(negedge cs_n) begin
    k = 0;
    if (sclk !== mode[1]) idle_err = idle_err + 1;   // SCLK must rest at CPOL when CS falls
    out_b = dev_tx[n_tx % 32];
    if (mode[0] == 1'b0) miso_r <= #8 out_b[7];      // CPHA = 0: bit 7 before the first edge
  end

  always @(sclk) if (!cs_n) begin : dev_edge
    reg leading, smp;
    edges = edges + 1;
    leading = (k % 2 == 0);
    smp = leading ^ mode[0];                         // CPHA 0: sample leading, 1: trailing
    if (smp) begin
      if ($realtime - t_mosi < 9.9) setup_err = setup_err + 1;
      t_sample = $realtime;
      in_b = {in_b[6:0], mosi};
    end else if (mode[0] == 1'b0) begin               // CPHA 0, trailing edge: next bit out
      if (k < 15) begin out_b = out_b << 1; miso_r <= #8 out_b[7]; end
    end else begin                                    // CPHA 1, leading edge: put a bit out
      miso_r <= #8 out_b[7 - k / 2];
    end
    if (k == 15) begin                                // the byte is complete
      dev_rx[n_rx % 32] = in_b; n_rx = n_rx + 1;
      n_tx = n_tx + 1;
      out_b = dev_tx[n_tx % 32];
      if (mode[0] == 1'b0) miso_r <= #8 out_b[7];    // the next byte's bit 7, ready early
      k = 0;
    end else k = k + 1;
  end

  // ---------------- bus tasks ----------------
  task store(input [3:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; addr = 0; wdata = 32'hx;
    end
  endtask
  task load(input [3:0] a, output [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 0; addr = a;
      #1 d = rdata;
      @(negedge clk); sel = 0;
    end
  endtask
  task check(input [3:0] a, input [31:0] want, input string what);
    reg [31:0] got;
    begin
      load(a, got);
      if (got === want) ok(what);
      else bad($sformatf("%0s: read 0x%0h = %h, expected %h", what, a, got, want));
    end
  endtask

  // one transfer: write DATA, count the cycles until BUSY = 0, read DATA
  integer busy_cycles;
  reg [31:0] got;
  task xfer(input [7:0] b, output [7:0] r);
    reg [31:0] s;
    begin
      @(negedge clk); sel = 1; we = 1; addr = 4'h0; wdata = {24'hABCDEF, b};
      @(negedge clk); we = 0; addr = 4'h4; wdata = 32'hx;
      busy_cycles = 1;
      #1 s = rdata;
      while (s[0] === 1'b1 && busy_cycles < 20000) begin
        @(negedge clk); busy_cycles = busy_cycles + 1; #1 s = rdata;
      end
      addr = 4'h0; #1 r = rdata[7:0];
      @(negedge clk); sel = 0;
    end
  endtask

  // a whole CS period in one mode: sends tx[0..n-1], the device answers ans[0..n-1]
  reg [7:0] tx [0:7];
  reg [7:0] ans [0:7];
  integer i, e0, rx0, sc_bad, len_bad, data_bad;
  reg [7:0] r;
  realtime t_last_edge;
  integer half_bad;
  reg [7:0] cur_div;
  always @(sclk) if (!cs_n) begin
    if (t_last_edge > 0 && edges > 1 && ($realtime - t_last_edge) > 0
        && ($realtime - t_last_edge) < 10.0 * (cur_div + 1) - 0.1) half_bad = half_bad + 1;
    t_last_edge = $realtime;
  end

  task run_mode(input [1:0] m, input [7:0] dv, input integer n, input string tag);
    begin
      mode = m; cur_div = dv;
      store(4'h8, {16'h0, dv, 6'h0, m});
      repeat (3) @(negedge clk);
      for (i = 0; i < n; i = i + 1) dev_tx[(n_tx + i) % 32] = ans[i];
      e0 = edges; rx0 = n_rx; idle_err = 0; setup_err = 0; hold_err = 0;
      sc_bad = 0; len_bad = 0; data_bad = 0; half_bad = 0; t_last_edge = 0;
      store(4'hC, 32'h0);                               // select
      repeat (4) @(negedge clk);
      for (i = 0; i < n; i = i + 1) begin
        xfer(tx[i], r);
        if (r !== ans[i]) data_bad = data_bad + 1;
        if (busy_cycles < 16 * (dv + 1) - 1 || busy_cycles > 16 * (dv + 1) + 3) len_bad = len_bad + 1;
        repeat (3) @(negedge clk);
        if (sclk !== m[1]) sc_bad = sc_bad + 1;          // back at rest between bytes
        t_last_edge = 0;
      end
      repeat (4) @(negedge clk);
      store(4'hC, 32'h1);                               // deselect
      for (i = 0; i < n; i = i + 1) if (dev_rx[(rx0 + i) % 32] !== tx[i]) data_bad = data_bad + 1000;

      if (data_bad == 0) ok($sformatf("%0s: %0d bytes both ways (master sent and received the right bytes)", tag, n));
      else if (data_bad >= 1000)
        bad($sformatf("%0s: the device received %h %h %h, expected %h %h %h (MOSI: MSB first, shifted on the right edges?)",
                      tag, dev_rx[rx0 % 32], dev_rx[(rx0 + 1) % 32], dev_rx[(rx0 + 2) % 32], tx[0], tx[1], tx[2]));
      else bad($sformatf("%0s: DATA read back wrong (last %h, expected %h): MISO sampled on the wrong edge or shifted wrong?", tag, r, ans[n - 1]));
      if (edges - e0 == 16 * n) ok($sformatf("%0s: exactly 16 SCLK edges per byte", tag));
      else bad($sformatf("%0s: %0d SCLK edges for %0d bytes, expected %0d", tag, edges - e0, n, 16 * n));
      if (idle_err == 0 && sc_bad == 0) ok($sformatf("%0s: SCLK rests at CPOL = %0d", tag, m[1]));
      else bad($sformatf("%0s: SCLK not at rest level %0d when CS falls or between bytes", tag, m[1]));
      if (setup_err == 0 && hold_err == 0) ok($sformatf("%0s: MOSI stable around every edge where the device samples it", tag));
      else bad($sformatf("%0s: MOSI changed within one clock cycle of a sampling edge (%0d before, %0d after): it must change on the OTHER edge", tag, setup_err, hold_err));
      if (len_bad == 0 && half_bad == 0) ok($sformatf("%0s: SCLK edges %0d cycles apart, BUSY for 16 x %0d cycles", tag, dv + 1, dv + 1));
      else bad($sformatf("%0s: timing: %0d bytes with BUSY not about 16 x (DIV+1) = %0d cycles (last %0d), %0d edges closer than DIV+1 cycles",
                         tag, len_bad, 16 * (dv + 1), busy_cycles, half_bad));
    end
  endtask

  integer j, e1, rx1;
  initial begin
    for (j = 0; j < 32; j = j + 1) dev_tx[j] = 8'h00;
    repeat (3) @(negedge clk); reset = 0;

    // ---- 1. reset ----
    if (cs_n === 1'b1 && sclk === 1'b0) ok("after reset: cs_n = 1 (nothing selected), SCLK = 0 (mode 0)");
    else bad($sformatf("after reset: cs_n = %b, sclk = %b, expected 1 and 0", cs_n, sclk));
    check(4'h4, 32'h0, "STATUS: not busy after reset");
    check(4'h8, 32'h0000_1800, "CTRL after reset: mode 0, DIV = 24 (0x18): SCLK = 1 MHz");
    check(4'hC, 32'h1, "CS reads 1 after reset");

    // ---- 2. CS is a plain register ----
    store(4'hC, 32'h0);
    if (cs_n === 1'b0) ok("writing 0 to CS: cs_n = 0"); else bad("writing 0 to CS did not pull cs_n low");
    check(4'hC, 32'h0, "CS reads back 0");
    store(4'hC, 32'h1);
    if (cs_n === 1'b1) ok("writing 1 to CS: cs_n = 1"); else bad("writing 1 to CS did not raise cs_n");
    if (sclk === 1'b0) ok("no SCLK edges from CS alone"); else bad("SCLK moved without a transfer");
    store(4'h8, 32'h0000_0503);
    check(4'h8, 32'h0000_0503, "CTRL reads back (mode 3, DIV = 5)");
    if (sclk === 1'b1) ok("CPOL = 1: SCLK rests high"); else bad("CPOL = 1 but SCLK is low while idle");
    check(4'h0, 32'h0, "DATA reads 0 before any transfer");

    // ---- 3. the four modes, fast clock (DIV = 2: an edge every 3 cycles) ----
    tx[0] = 8'hA6; tx[1] = 8'h3C; tx[2] = 8'h81; tx[3] = 8'hF0; tx[4] = 8'h0B;
    ans[0] = 8'h59; ans[1] = 8'hC3; ans[2] = 8'h7E; ans[3] = 8'h0F; ans[4] = 8'hD4;
    run_mode(2'd0, 8'd2, 5, "mode 0 (CPOL 0, CPHA 0)");
    run_mode(2'd1, 8'd2, 5, "mode 1 (CPOL 0, CPHA 1)");
    run_mode(2'd2, 8'd2, 5, "mode 2 (CPOL 1, CPHA 0)");
    run_mode(2'd3, 8'd2, 5, "mode 3 (CPOL 1, CPHA 1)");

    // ---- 4. the fastest clock (DIV = 0: an edge every cycle, 25 MHz) and the default 1 MHz ----
    tx[0] = 8'h9F; tx[1] = 8'h00; tx[2] = 8'h00;
    ans[0] = 8'hFF; ans[1] = 8'hEF; ans[2] = 8'h40;
    run_mode(2'd0, 8'd0, 3, "mode 0 at DIV = 0 (25 MHz)");
    run_mode(2'd3, 8'd0, 3, "mode 3 at DIV = 0 (25 MHz)");
    run_mode(2'd0, 8'd24, 2, "mode 0 at DIV = 24 (1 MHz)");

    // ---- 5. a write to DATA while BUSY is ignored ----
    mode = 0; store(4'h8, 32'h0000_0400);
    dev_tx[n_tx % 32] = 8'h66; dev_tx[(n_tx + 1) % 32] = 8'h77;
    e1 = edges; rx1 = n_rx;
    store(4'hC, 32'h0);
    store(4'h0, 32'h0000_0012);                         // start a transfer of 0x12...
    repeat (10) @(negedge clk);
    store(4'h0, 32'h0000_0034);                         // ...and write again in the middle
    repeat (100) @(negedge clk);
    store(4'hC, 32'h1);
    if (n_rx - rx1 == 1 && dev_rx[rx1 % 32] == 8'h12 && edges - e1 == 16)
      ok("a write to DATA while BUSY is ignored: one byte 0x12, 16 edges");
    else bad($sformatf("write to DATA while BUSY: the device got %0d bytes (first %h), %0d edges; expected 1 byte 0x12, 16 edges",
                       n_rx - rx1, dev_rx[rx1 % 32], edges - e1));
    check(4'h0, 32'h66, "DATA holds the byte received in that transfer");

    // ---- 6. other addresses and sel ----
    check(4'h1, 32'h0, "address 0x1 has no register: reads 0");
    @(negedge clk); we = 1; sel = 0; addr = 4'hC; wdata = 0;
    @(negedge clk); we = 0;
    if (cs_n === 1'b1) ok("a write with sel = 0 (another device) changes nothing");
    else bad("a write with sel = 0 changed CS");

    // ---- 7. reset in the middle of a transfer ----
    store(4'hC, 32'h0);
    store(4'h8, 32'h0000_0A02);                         // mode 2: SCLK rests high
    store(4'h0, 32'h0000_00F0);
    repeat (30) @(negedge clk);
    @(negedge clk); reset = 1; @(negedge clk); reset = 0;
    if (cs_n === 1'b1 && sclk === 1'b0) ok("reset in a transfer: cs_n = 1, SCLK back at 0 (mode 0)");
    else bad($sformatf("reset in a transfer: cs_n = %b, sclk = %b", cs_n, sclk));
    check(4'h4, 32'h0, "... and not busy");
    check(4'h8, 32'h0000_1800, "... and CTRL back to mode 0, DIV = 24");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end

  initial begin #2000000; $display("TIMEOUT"); $finish; end
endmodule
