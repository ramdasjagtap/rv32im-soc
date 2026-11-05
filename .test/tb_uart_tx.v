// tb_uart_tx.v - unit test for code/uart_tx.v (step 8a: the 8N1 transmitter)
//
//   module uart_tx #(parameter CLKS_PER_BIT = 868)
//                  (input clk, reset, start, input [7:0] data,
//                   output reg tx, output wire busy);
//
// The frame on `tx` (8N1, like every PC terminal expects):
//   idle 1 | start 0 | d0 d1 d2 d3 d4 d5 d6 d7 (LSB first) | stop 1 | idle 1 ...
// every bit exactly CLKS_PER_BIT clock cycles long.
//
// The test uses CLKS_PER_BIT = 16 so that it runs fast; the design must work for any
// value (868 at 100 MHz and 115200 baud). It records `tx` every clock cycle after
// start and compares it with the exact waveform, which checks the bit order, every
// bit's length and the stop bit. It also checks:
//   * data is copied at start (the testbench changes `data` right after start)
//   * busy is 1 for the whole frame and drops right after the stop bit
//   * a start while busy is ignored
//   * back-to-back bytes (start in the cycle after busy drops)
//   * reset in the middle of a frame (tx goes back to 1, busy to 0)
//
// Run:  make test-uart-tx
//   or  iverilog -g2012 -o tb_uart_tx.vvp .test/tb_uart_tx.v code/uart_tx.v && vvp tb_uart_tx.vvp
//
// Timing: inputs change on the FALLING edge, outputs are checked after the RISING edge.
`timescale 1ns/1ps

module tb_uart_tx;
  localparam integer CPB = 16;              // clocks per bit in this test
  localparam integer FRAME = 10 * CPB;      // start + 8 data + stop
  localparam integer MAX_DELAY = 2;         // start -> falling edge of the start bit

  reg        clk = 0, reset = 1, start = 0;
  reg  [7:0] data = 8'h00;
  wire       tx, busy;

  always #5 clk = ~clk;

  uart_tx #(.CLKS_PER_BIT(CPB)) dut(.clk(clk), .reset(reset), .start(start), .data(data),
                                    .tx(tx), .busy(busy));

  integer pass = 0, fail = 0;

  // a transmitter that never finishes would hang the test: stop it with a clear message
  initial begin
    #(200 * FRAME * 10);
    $display("FAIL  timeout: busy never went back to 0 (does the bit counter ever reach its end value?)");
    $display("%0d FAILED, %0d passed", fail + 1, pass);
    $finish;
  end

  reg [FRAME + 40 - 1:0] seen;      // tx, one bit per cycle after start
  reg [FRAME + 40 - 1:0] busy_seen;

  // expected level of the line `k` cycles after the start bit began
  function expect_level(input [7:0] d, input integer k);
    integer bitno;
    begin
      bitno = k / CPB;
      if (bitno == 0)      expect_level = 1'b0;          // start bit
      else if (bitno <= 8) expect_level = d[bitno - 1];  // data, LSB first
      else                 expect_level = 1'b1;          // stop bit and idle
    end
  endfunction

  function [8*10-1:0] level_name(input integer k);
    integer bitno;
    begin
      bitno = k / CPB;
      if (bitno == 0) level_name = "start bit";
      else if (bitno <= 8) begin level_name = "data bit "; level_name[7:0] = "0" + bitno - 1; end
      else level_name = "stop bit";
    end
  endfunction

  // send one byte the way the CPU would, record the line, check the frame
  task send_and_check(input [7:0] d, input [8*24-1:0] why, input integer garble);
    integer k, off, bad, busy_end;
    begin
      @(negedge clk);
      data = d; start = 1;
      for (k = 0; k < FRAME + 40; k = k + 1) begin
        @(posedge clk); #1;                    // k = 0: the edge that sees start
        seen[k] = tx; busy_seen[k] = busy;
        if (k == 0) begin
          @(negedge clk);
          start = 0;
          if (garble) data = ~d;               // the store is over: data is gone
        end
      end
      // where does the start bit begin?
      off = -1;
      for (k = 0; k <= MAX_DELAY + 1; k = k + 1) if (off < 0 && seen[k] === 1'b0) off = k;
      bad = 0;
      if (off < 0) begin
        fail = fail + 1; bad = 1;
        $display("FAIL  0x%h  no start bit within %0d cycles of start (tx = %b)   %0s", d, MAX_DELAY + 1, seen[0], why);
      end else begin
        for (k = 0; k < FRAME && !bad; k = k + 1)
          if (seen[off + k] !== expect_level(d, k)) begin
            fail = fail + 1; bad = 1;
            $display("FAIL  0x%h  %0s: cycle %0d of the frame is %b, expected %b   %0s",
                     d, level_name(k), k, seen[off + k], expect_level(d, k), why);
          end
        // busy: 1 for the whole frame, 0 within 2 cycles after it
        for (k = 0; k < off + FRAME - 1 && !bad; k = k + 1)
          if (busy_seen[k] !== 1'b1) begin
            fail = fail + 1; bad = 1;
            $display("FAIL  0x%h  busy is %b in cycle %0d, inside the frame   %0s", d, busy_seen[k], k, why);
          end
        busy_end = -1;
        for (k = off + FRAME - 1; k < off + FRAME + 3; k = k + 1)
          if (busy_end < 0 && busy_seen[k] === 1'b0) busy_end = k;
        if (!bad && busy_end < 0) begin
          fail = fail + 1; bad = 1;
          $display("FAIL  0x%h  busy still 1 more than 2 cycles after the stop bit   %0s", d, why);
        end
        if (!bad) begin
          pass = pass + 1;
          $display("PASS  0x%h  frame correct, start bit %0d cycle(s) after start   %0s", d, off, why);
        end
      end
      // let the line go idle before the next test
      while (busy) @(posedge clk);
    end
  endtask

  integer i, k, r, edges, saw_two, ok;
  reg [7:0] d;

  initial begin
    repeat (2) @(posedge clk); #1;
    if (tx !== 1'b1 || busy !== 1'b0) begin
      fail = fail + 1; $display("FAIL  during reset tx must be 1 and busy 0 (tx=%b busy=%b)", tx, busy);
    end
    @(negedge clk); reset = 0;
    repeat (3) @(posedge clk); #1;
    if (tx !== 1'b1 || busy !== 1'b0) begin
      fail = fail + 1; $display("FAIL  idle: tx must be 1 and busy 0 (tx=%b busy=%b)", tx, busy);
    end else begin
      pass = pass + 1; $display("PASS  idle line is 1, busy is 0");
    end

    $display("---- frames ----");
    send_and_check(8'h41, "'A' = 0100_0001", 1);
    send_and_check(8'h00, "all zeros", 1);
    send_and_check(8'hFF, "all ones", 1);
    send_and_check(8'h55, "0101_0101", 1);
    send_and_check(8'hAA, "1010_1010", 1);
    send_and_check(8'h80, "only the MSB", 1);
    send_and_check(8'h01, "only the LSB", 1);
    r = 0;
    for (i = 0; i < 40; i = i + 1) begin
      d = $random;
      send_and_check(d, "random", 1);
    end

    $display("---- protocol ----");
    // a start while busy must be ignored: busy must not last longer than one frame
    @(negedge clk); data = 8'h3C; start = 1;
    @(negedge clk); start = 0; data = 8'hC3;
    edges = 1;
    repeat (3 * CPB) begin @(posedge clk); edges = edges + 1; end
    @(negedge clk); start = 1;                    // while busy: ignore
    @(negedge clk); start = 0;
    edges = edges + 2;
    #1;
    while (busy) begin @(posedge clk); #1; edges = edges + 1; end
    if (edges <= FRAME + MAX_DELAY + 4 && tx === 1'b1) begin
      pass = pass + 1; $display("PASS  a start while busy is ignored (no second frame)");
    end else begin
      fail = fail + 1; $display("FAIL  a start while busy started a second frame (busy for %0d cycles, one frame is %0d)", edges, FRAME);
    end
    // back to back: start again in the cycle right after busy drops
    @(negedge clk); data = 8'h12; start = 1;
    @(negedge clk); start = 0;
    while (busy) @(negedge clk);
    data = 8'h34; start = 1;
    @(negedge clk); start = 0;
    #1;
    ok = 0;
    for (k = 0; k < MAX_DELAY + 2; k = k + 1) begin @(posedge clk); #1; if (busy) ok = 1; end
    if (ok) begin pass = pass + 1; $display("PASS  back-to-back: a new byte starts right after busy drops"); end
    else begin fail = fail + 1; $display("FAIL  back-to-back: start right after busy dropped was ignored"); end
    while (busy) @(posedge clk);
    // reset in the middle of a frame
    @(negedge clk); data = 8'h00; start = 1;
    @(negedge clk); start = 0;
    repeat (4 * CPB) @(posedge clk);
    @(negedge clk); reset = 1;
    @(posedge clk); #1;
    if (tx === 1'b1 && busy === 1'b0) begin pass = pass + 1; $display("PASS  reset in the middle of a frame: tx = 1, busy = 0"); end
    else begin fail = fail + 1; $display("FAIL  reset in the middle of a frame: tx=%b busy=%b, expected 1 0", tx, busy); end
    @(negedge clk); reset = 0;
    send_and_check(8'h5A, "first byte after reset", 1);

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
