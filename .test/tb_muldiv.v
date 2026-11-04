// tb_muldiv.v - unit test for code/muldiv.v
//
// Step 7a: muldiv.v did all 8 M operations. From step 7d on, the divides live in
// divider.v (tested by tb_divider.v), so this test checks only the 4 multiplies:
// run it with +all to check the divides in muldiv.v as well (the 7a version).
//
//   module muldiv (input [31:0] a, input [31:0] b, input [2:0] funct3,
//                  output reg [31:0] result);
//
//   funct3: 000 mul  001 mulh  010 mulhsu  011 mulhu
//           100 div  101 divu  110 rem     111 remu
//
// Part 1 checks the corner cases from lessons 2, 5 and 8 of course 3 by hand-picked
// values. Part 2 checks 20,000 operand pairs per operation against the reference
// model below, with the special values 0, 1, -1, MIN and MAX mixed in often.
//
// Run:
//   make test-muldiv
// or
//   iverilog -g2012 -o tb_muldiv.vvp .test/tb_muldiv.v code/muldiv.v && vvp tb_muldiv.vvp
`timescale 1ns/1ps

module tb_muldiv;
  reg  [31:0] a, b;
  reg  [2:0]  funct3;
  wire [31:0] result;

  muldiv dut(.a(a), .b(b), .funct3(funct3), .result(result));

  localparam [31:0] MIN = 32'h8000_0000, MAX = 32'h7FFF_FFFF, ONES = 32'hFFFF_FFFF;

  // ---------------- reference model: the RISC-V M rules ----------------
  function [31:0] expect_of(input [2:0] f, input [31:0] x, input [31:0] y);
    reg signed [63:0] sx, sy, p;
    reg        [63:0] ux, uy, up;
    reg signed [31:0] q, r;     // signed results kept in their own regs: a ?: with an
    begin                       // unsigned constant would turn the divide unsigned
      sx = {{32{x[31]}}, x};  sy = {{32{y[31]}}, y};
      ux = {32'b0, x};        uy = {32'b0, y};
      q = $signed(x) / $signed(y);
      r = $signed(x) % $signed(y);
      case (f)
        3'b000: begin up = ux * uy; expect_of = up[31:0]; end                 // mul
        3'b001: begin p  = sx * sy; expect_of = p[63:32]; end                 // mulh
        3'b010: begin p  = sx * $signed(uy); expect_of = p[63:32]; end        // mulhsu
        3'b011: begin up = ux * uy; expect_of = up[63:32]; end                // mulhu
        3'b100: if (y == 0) expect_of = ONES;                                 // div
                else if (x == MIN && y == ONES) expect_of = MIN;
                else expect_of = q;
        3'b101: expect_of = (y == 0) ? ONES : x / y;                          // divu
        3'b110: if (y == 0) expect_of = x;                                    // rem
                else if (x == MIN && y == ONES) expect_of = 32'h0;
                else expect_of = r;
        3'b111: expect_of = (y == 0) ? x : x % y;                             // remu
      endcase
    end
  endfunction

  function [8*6-1:0] name(input [2:0] f);
    case (f)
      3'b000: name = "mul";    3'b001: name = "mulh";  3'b010: name = "mulhsu"; 3'b011: name = "mulhu";
      3'b100: name = "div";    3'b101: name = "divu";  3'b110: name = "rem";    3'b111: name = "remu";
    endcase
  endfunction

  integer pass = 0, fail = 0, shown = 0;

  integer all_ops;
  task check(input [2:0] f, input [31:0] x, input [31:0] y, input [31:0] want, input [8*28-1:0] why);
    begin
      if (f[2] && !all_ops) disable check;
      a = x; b = y; funct3 = f;
      #1;
      if (result === want) begin
        pass = pass + 1;
        $display("PASS  %-6s %h, %h = %h   %0s", name(f), x, y, result, why);
      end else begin
        fail = fail + 1;
        $display("FAIL  %-6s %h, %h = %h, expected %h   %0s", name(f), x, y, result, want, why);
      end
    end
  endtask

  // a mix of special and random operands
  function [31:0] pick(input integer r);
    case (r & 7)
      0: pick = 32'h0;
      1: pick = 32'h1;
      2: pick = ONES;
      3: pick = MIN;
      4: pick = MAX;
      5: pick = $random & 32'h0000_00FF;     // small numbers
      default: pick = $random;
    endcase
  endfunction

  integer i, f, rnd_fail;
  reg [31:0] x, y, want;

  initial begin
    all_ops = $test$plusargs("all");
    $display("---- part 1: corner cases (%0s) ----", all_ops ? "all 8 operations" : "the 4 multiplies");
    check(3'b000, 32'd6, 32'd7, 32'd42, "6 * 7");
    check(3'b000, ONES, 32'd2, 32'hFFFF_FFFE, "-1 * 2, low half");
    check(3'b001, ONES, 32'd2, ONES, "mulh: -1 * 2 = -2");
    check(3'b010, ONES, 32'd2, ONES, "mulhsu: -1 * 2 = -2");
    check(3'b011, ONES, 32'd2, 32'h1, "mulhu: 4294967295 * 2");
    check(3'b001, MIN, MIN, 32'h4000_0000, "most negative squared");
    check(3'b011, ONES, ONES, 32'hFFFF_FFFE, "largest unsigned squared");
    check(3'b010, ONES, ONES, ONES, "-1 * 4294967295");
    check(3'b010, 32'd2, ONES, 32'h1, "mulhsu: 2 * 4294967295");
    check(3'b100, 32'd7, 32'hFFFF_FFFE, 32'hFFFF_FFFD, "7 / -2 = -3 (toward zero)");
    check(3'b100, 32'hFFFF_FFF9, 32'd2, 32'hFFFF_FFFD, "-7 / 2 = -3");
    check(3'b110, 32'hFFFF_FFF9, 32'd2, ONES, "-7 % 2 = -1 (sign of a)");
    check(3'b110, 32'd7, 32'hFFFF_FFFE, 32'd1, "7 % -2 = 1");
    check(3'b101, 32'd147, 32'd11, 32'd13, "147 / 11");
    check(3'b111, 32'd147, 32'd11, 32'd4, "147 % 11");
    check(3'b100, 32'd5, 32'd0, ONES, "div by zero = -1");
    check(3'b100, 32'hFFFF_FFFB, 32'd0, ONES, "-5 / 0 = -1, not +1");
    check(3'b101, 32'd5, 32'd0, ONES, "divu by zero = all ones");
    check(3'b110, 32'hFFFF_FFFB, 32'd0, 32'hFFFF_FFFB, "rem by zero = dividend");
    check(3'b111, 32'd5, 32'd0, 32'd5, "remu by zero = dividend");
    check(3'b100, MIN, ONES, MIN, "overflow: MIN / -1 = MIN");
    check(3'b110, MIN, ONES, 32'h0, "overflow: MIN % -1 = 0");
    check(3'b101, MIN, ONES, 32'h0, "divu: 0x80000000 / 0xFFFFFFFF");
    check(3'b111, MIN, ONES, MIN, "remu: 0x80000000 % 0xFFFFFFFF");

    $display("---- part 2: 20000 operand pairs per operation ----");
    for (f = 0; f < (all_ops ? 8 : 4); f = f + 1) begin
      rnd_fail = 0;
      for (i = 0; i < 20000; i = i + 1) begin
        x = pick($random); y = pick($random);
        want = expect_of(f[2:0], x, y);
        a = x; b = y; funct3 = f[2:0];
        #1;
        if (result !== want) begin
          rnd_fail = rnd_fail + 1;
          if (shown < 12) begin
            shown = shown + 1;
            $display("FAIL  %-6s %h, %h = %h, expected %h", name(f[2:0]), x, y, result, want);
          end
        end
      end
      if (rnd_fail == 0) begin
        pass = pass + 1;
        $display("PASS  %-6s 20000 random operand pairs", name(f[2:0]));
      end else begin
        fail = fail + 1;
        $display("FAIL  %-6s %0d of 20000 random operand pairs wrong", name(f[2:0]), rnd_fail);
      end
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
