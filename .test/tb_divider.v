// tb_divider.v - unit test for code/divider.v (step 7d: the iterative divider)
//
//   module divider (input clk, reset, start, input [31:0] a, b, input [1:0] op,
//                   output reg busy, output reg done, output reg [31:0] result);
//
//   op = funct3[1:0]:  00 div   01 divu   10 rem   11 remu
//
// The protocol the pipeline relies on (course 3, lesson 7):
//   * start is 1 for one cycle; a and b are valid ONLY in that cycle
//     (this testbench puts garbage on them right after, like the forwarding
//     paths would), so the divider must copy them
//   * busy is 1 while the divider works
//   * done is 1 for EXACTLY one cycle, together with the result
//   * a new start may come in the cycle right after done (back-to-back divides)
//   * reset in the middle of a divide stops it (busy = done = 0)
//
// Checks: the corner cases, 4,000 random operand pairs per operation, back-to-back
// divides, reset while busy, and the latency (cycles from start to done).
//
// Run:  make test-divider
//   or  iverilog -g2012 -o tb_divider.vvp .test/tb_divider.v code/divider.v && vvp tb_divider.vvp
//
// Timing: inputs change on the FALLING edge, outputs are checked after the RISING edge.
`timescale 1ns/1ps

module tb_divider;
  reg         clk = 0, reset = 1, start = 0;
  reg  [31:0] a = 0, b = 0;
  reg  [1:0]  op = 0;
  wire        busy, done;
  wire [31:0] result;

  always #5 clk = ~clk;

  divider dut(.clk(clk), .reset(reset), .start(start), .a(a), .b(b), .op(op),
              .busy(busy), .done(done), .result(result));

  localparam [31:0] MIN = 32'h8000_0000, MAX = 32'h7FFF_FFFF, ONES = 32'hFFFF_FFFF;
  localparam integer TIMEOUT = 200;

  // ---------------- reference model: the RISC-V rules ----------------
  function [31:0] expect_of(input [1:0] o, input [31:0] x, input [31:0] y);
    reg signed [31:0] q, r;
    begin
      q = $signed(x) / $signed(y);
      r = $signed(x) % $signed(y);
      case (o)
        2'b00: if (y == 0) expect_of = ONES;                      // div
               else if (x == MIN && y == ONES) expect_of = MIN;
               else expect_of = q;
        2'b01: expect_of = (y == 0) ? ONES : x / y;               // divu
        2'b10: if (y == 0) expect_of = x;                         // rem
               else if (x == MIN && y == ONES) expect_of = 32'h0;
               else expect_of = r;
        2'b11: expect_of = (y == 0) ? x : x % y;                  // remu
      endcase
    end
  endfunction

  function [8*4-1:0] name(input [1:0] o);
    case (o) 2'b00: name = "div"; 2'b01: name = "divu"; 2'b10: name = "rem"; 2'b11: name = "remu"; endcase
  endfunction

  integer pass = 0, fail = 0, shown = 0, lat_min = 1 << 30, lat_max = 0;
  integer err;                      // errors found by the last run_div

  // one divide, exactly as the pipeline drives it
  task run_div(input [1:0] o, input [31:0] x, input [31:0] y, output [31:0] got, output integer cycles);
    integer n, done_cycles;
    begin
      err = 0;
      @(negedge clk);
      a = x; b = y; op = o; start = 1;
      @(negedge clk);
      start = 0;
      a = $random; b = $random; op = $random;      // the operands are gone after start
      n = 1; done_cycles = 0; got = 32'hx;
      while (!done && n < TIMEOUT) begin
        @(posedge clk); #1; n = n + 1;
      end
      cycles = n;
      if (!done) begin
        err = 1;
        got = 32'hx;
      end else begin
        got = result;
        @(posedge clk); #1;                          // done must drop after one cycle
        if (done) begin
          err = 2;
          if (shown < 12) begin shown = shown + 1;
            $display("FAIL  done stayed high for more than one cycle (%0s %h, %h)", name(o), x, y); end
        end
      end
    end
  endtask

  task check(input [1:0] o, input [31:0] x, input [31:0] y, input [8*30-1:0] why);
    reg [31:0] got, want;
    integer cyc;
    begin
      want = expect_of(o, x, y);
      run_div(o, x, y, got, cyc);
      if (err == 1) begin
        fail = fail + 1;
        $display("FAIL  %-4s %h, %h: no done within %0d cycles   %0s", name(o), x, y, TIMEOUT, why);
      end else if (got !== want || err) begin
        fail = fail + 1;
        $display("FAIL  %-4s %h, %h = %h, expected %h   %0s", name(o), x, y, got, want, why);
      end else begin
        pass = pass + 1;
        if (cyc < lat_min) lat_min = cyc;
        if (cyc > lat_max) lat_max = cyc;
        $display("PASS  %-4s %h, %h = %h   (%0d cycles)  %0s", name(o), x, y, got, cyc, why);
      end
    end
  endtask

  function [31:0] pick(input integer r);
    case (r & 7)
      0: pick = 32'h0;  1: pick = 32'h1;  2: pick = ONES;  3: pick = MIN;  4: pick = MAX;
      5: pick = $random & 32'h0000_00FF;
      default: pick = $random;
    endcase
  endfunction

  integer i, o, rnd_fail, cyc, saw_busy;
  reg [31:0] x, y, got, want;

  initial begin
    repeat (2) @(posedge clk);
    #1;
    if (busy !== 1'b0 || done !== 1'b0) begin
      fail = fail + 1;
      $display("FAIL  during reset busy and done must be 0 (busy=%b done=%b)", busy, done);
    end
    @(negedge clk); reset = 0;

    $display("---- part 1: corner cases ----");
    check(2'b00, 32'd7, 32'hFFFF_FFFE, "7 / -2 = -3");
    check(2'b00, 32'hFFFF_FFF9, 32'd2, "-7 / 2 = -3");
    check(2'b00, 32'hFFFF_FFF9, 32'hFFFF_FFFE, "-7 / -2 = 3");
    check(2'b10, 32'hFFFF_FFF9, 32'd2, "-7 % 2 = -1");
    check(2'b10, 32'd7, 32'hFFFF_FFFE, "7 % -2 = 1");
    check(2'b01, 32'd147, 32'd11, "147 / 11 = 13");
    check(2'b11, 32'd147, 32'd11, "147 % 11 = 4");
    check(2'b01, ONES, 32'd1, "0xFFFFFFFF / 1");
    check(2'b01, ONES, ONES, "0xFFFFFFFF / 0xFFFFFFFF");
    check(2'b00, 32'd5, 32'd0, "div by zero = -1");
    check(2'b00, 32'hFFFF_FFFB, 32'd0, "-5 / 0 = -1, not +1");
    check(2'b01, 32'd5, 32'd0, "divu by zero = all ones");
    check(2'b10, 32'hFFFF_FFFB, 32'd0, "rem by zero = dividend");
    check(2'b11, 32'd5, 32'd0, "remu by zero = dividend");
    check(2'b00, MIN, ONES, "overflow: MIN / -1 = MIN");
    check(2'b10, MIN, ONES, "overflow: MIN % -1 = 0");
    check(2'b00, MIN, 32'd1, "MIN / 1");
    check(2'b00, 32'd0, 32'd3, "0 / 3");

    $display("---- part 2: 4000 random operand pairs per operation ----");
    for (o = 0; o < 4; o = o + 1) begin
      rnd_fail = 0;
      for (i = 0; i < 4000; i = i + 1) begin
        x = pick($random); y = pick($random);
        want = expect_of(o[1:0], x, y);
        run_div(o[1:0], x, y, got, cyc);
        if (err || got !== want) begin
          rnd_fail = rnd_fail + 1;
          if (shown < 12) begin shown = shown + 1;
            $display("FAIL  %-4s %h, %h = %h, expected %h", name(o[1:0]), x, y, got, want); end
        end else begin
          if (cyc < lat_min) lat_min = cyc;
          if (cyc > lat_max) lat_max = cyc;
        end
      end
      if (rnd_fail == 0) begin pass = pass + 1; $display("PASS  %-4s 4000 random operand pairs", name(o[1:0])); end
      else begin fail = fail + 1; $display("FAIL  %-4s %0d of 4000 random operand pairs wrong", name(o[1:0]), rnd_fail); end
    end

    $display("---- part 3: protocol ----");
    // back to back: a new start in the cycle right after done
    @(negedge clk); a = 32'd100; b = 32'd7; op = 2'b00; start = 1;
    @(negedge clk); start = 0; a = $random; b = $random;
    i = 0; while (!done && i < TIMEOUT) begin @(posedge clk); #1; i = i + 1; end
    got = result;
    @(negedge clk); a = 32'd100; b = 32'd14; op = 2'b10; start = 1;   // the cycle after done
    @(negedge clk); start = 0; a = $random; b = $random;
    i = 0; while (!done && i < TIMEOUT) begin @(posedge clk); #1; i = i + 1; end
    if (got === 32'd14 && done && result === 32'd2) begin
      pass = pass + 1; $display("PASS  back-to-back: 100 / 7 = 14, then 100 %% 14 = 2 started right after done");
    end else begin
      fail = fail + 1; $display("FAIL  back-to-back divides: got %h then %h (done=%b), expected 0000000e then 00000002", got, result, done);
    end
    // busy is seen while working
    @(negedge clk); a = 32'd1000; b = 32'd3; op = 2'b01; start = 1;
    @(negedge clk); start = 0;
    saw_busy = 0;
    i = 0; while (!done && i < TIMEOUT) begin @(posedge clk); #1; if (busy) saw_busy = 1; i = i + 1; end
    if (saw_busy) begin pass = pass + 1; $display("PASS  busy is 1 while the divider works"); end
    else begin fail = fail + 1; $display("FAIL  busy never went to 1 during a divide"); end
    // reset in the middle of a divide
    @(negedge clk); a = 32'd1000; b = 32'd3; op = 2'b01; start = 1;
    @(negedge clk); start = 0;
    repeat (5) @(negedge clk);
    reset = 1;
    @(posedge clk); #1;
    if (busy === 1'b0 && done === 1'b0) begin pass = pass + 1; $display("PASS  reset while busy stops the divide"); end
    else begin fail = fail + 1; $display("FAIL  reset while busy: busy=%b done=%b, expected 0 0", busy, done); end
    @(negedge clk); reset = 0;
    check(2'b01, 32'd1000, 32'd3, "first divide after reset");

    $display("");
    $display("latency (start to done): %0d to %0d cycles", lat_min, lat_max);
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
