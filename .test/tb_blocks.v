// tb_blocks.v - unit tests for the pipeline building blocks
//
//   flopenr   register with enable          (stall: freeze PC)
//   flopenrc  register with enable + clear  (stall + flush: IF/ID)
//   floprc    register with clear           (flush: ID/EX bubble)
//   mux3      3-input mux                   (forwarding)
//
// Run:
//   iverilog -g2012 -o tb_blocks.vvp .test/tb_blocks.v \
//            code/flopenr.v code/flopenrc.v code/floprc.v code/mux3.v
//   vvp tb_blocks.vvp
//
// Timing rule used everywhere: inputs change on the FALLING edge,
// results are checked 1 ns after the RISING edge.
`timescale 1ns/1ps

module tb_blocks;
  localparam W = 8;

  reg          clk = 0;
  reg          reset, en, clear;
  reg  [W-1:0] d;
  reg  [W-1:0] d0, d1, d2;
  reg  [1:0]   sel;
  wire [W-1:0] q_enr, q_enrc, q_rc, y;

  always #5 clk = ~clk;

  flopenr  #(W) u_enr  (.clk(clk), .reset(reset), .en(en),                 .d(d), .q(q_enr));
  flopenrc #(W) u_enrc (.clk(clk), .reset(reset), .en(en), .clear(clear),  .d(d), .q(q_enrc));
  floprc   #(W) u_rc   (.clk(clk), .reset(reset),          .clear(clear),  .d(d), .q(q_rc));
  mux3     #(W) u_mux  (.d0(d0), .d1(d1), .d2(d2), .sel(sel), .y(y));

  integer pass = 0, fail = 0;

  task check(input [W-1:0] got, input [W-1:0] expected, input [8*40-1:0] name);
    begin
      if (got === expected) begin
        pass = pass + 1;
        $display("PASS  %0s", name);
      end else begin
        fail = fail + 1;
        $display("FAIL  %0s   got=%h expected=%h", name, got, expected);
      end
    end
  endtask

  // set inputs on the falling edge, then let one rising edge happen
  task step(input r, input e, input c, input [W-1:0] data);
    begin
      @(negedge clk);
      reset = r; en = e; clear = c; d = data;
      @(posedge clk); #1;
    end
  endtask

  initial begin
    reset = 0; en = 0; clear = 0; d = 0;
    d0 = 8'h11; d1 = 8'h22; d2 = 8'h33; sel = 0;

    // ---------------- all three registers together ----------------
    //          reset en clear  d
    step(1,    0, 0,   8'hFF);
    check(q_enr,  8'h00, "flopenr  reset -> 0");
    check(q_enrc, 8'h00, "flopenrc reset -> 0");
    check(q_rc,   8'h00, "floprc   reset -> 0");

    step(0,    1, 0,   8'hA5);
    check(q_enr,  8'hA5, "flopenr  en=1 loads d");
    check(q_enrc, 8'hA5, "flopenrc en=1 loads d");
    check(q_rc,   8'hA5, "floprc   loads d");

    step(0,    0, 0,   8'h3C);                    // d changes, en = 0
    check(q_enr,  8'hA5, "flopenr  en=0 HOLDS (stall)");
    check(q_enrc, 8'hA5, "flopenrc en=0 HOLDS (stall)");
    check(q_rc,   8'h3C, "floprc   has no enable: loads");

    step(0,    1, 0,   8'h3C);
    check(q_enr,  8'h3C, "flopenr  en=1 loads again");
    check(q_enrc, 8'h3C, "flopenrc en=1 loads again");

    step(0,    1, 1,   8'h77);                    // clear while enabled
    check(q_enrc, 8'h00, "flopenrc en=1 clear=1 -> 0 (flush)");
    check(q_rc,   8'h00, "floprc   clear=1 -> 0 (bubble)");

    step(0,    1, 0,   8'h5A);
    check(q_enrc, 8'h5A, "flopenrc loads after clear");

    step(0,    0, 1,   8'h99);                    // clear while stalled
    check(q_enrc, 8'h5A, "flopenrc en=0 clear=1 HOLDS");

    // reset in the middle of operation (asynchronous: no clock edge needed)
    @(negedge clk);
    reset = 1; #1;
    check(q_enr,  8'h00, "flopenr  async reset");
    check(q_enrc, 8'h00, "flopenrc async reset");
    check(q_rc,   8'h00, "floprc   async reset");
    reset = 0;

    // ---------------- mux3 (combinational: no clock) ----------------
    sel = 2'b00; #1; check(y, 8'h11, "mux3 sel=00 -> d0");
    sel = 2'b01; #1; check(y, 8'h22, "mux3 sel=01 -> d1");
    sel = 2'b10; #1; check(y, 8'h33, "mux3 sel=10 -> d2");
    d2 = 8'h44;  #1; check(y, 8'h44, "mux3 follows d2 change");

    $display("----------------------------------------");
    $display("%0d passed, %0d failed", pass, fail);
    if (fail == 0) $display("ALL BLOCK TESTS PASSED");
    else           $display("SOME BLOCK TESTS FAILED");
    $finish;
  end
endmodule
