// tb_pwm.v - unit test for code/pwm.v, four PWM channels (step 14a-1)
//
//   module pwm (input clk, reset, sel, we, input [4:0] addr, input [31:0] wdata,
//               output reg [31:0] rdata, output [3:0] pwm_out, output [3:0] pwm_en);
//
//   addr 0x00  PERIOD   clocks in one period, shared by the four channels. After reset 50000
//   addr 0x04  ENABLE   bits 3:0, one per channel. After reset 0. All 0 stops the counter
//   addr 0x10, 0x14, 0x18, 0x1C  DUTY0..DUTY3   clocks with the pin at 1. After reset 0
//   pwm_out[n] = 1 while channel n is enabled and the counter is below its duty.
//   A new PERIOD or DUTY takes effect when a period ends (shadow registers), or at once
//   while all channels are off.
//
// Run:  make test-pwm        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_pwm;
  localparam PERIOD = 5'h00, ENABLE = 5'h04, DUTY0 = 5'h10, DUTY1 = 5'h14, DUTY2 = 5'h18, DUTY3 = 5'h1C;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [4:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire [3:0]  pwm_out, pwm_en;

  always #10 clk = ~clk;                       // 50 MHz

  pwm dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata), .rdata(rdata),
          .pwm_out(pwm_out), .pwm_en(pwm_en));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask

  task store(input s, input [4:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = s; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; wdata = 32'hFFFF_FFFF;
    end
  endtask
  reg [31:0] v;
  task load(input [4:0] a);
    begin @(negedge clk); sel = 1; we = 0; addr = a; #1 v = rdata; @(negedge clk); sel = 0; end
  endtask

  // look at the pins for n clocks: how many clocks high, how many rising edges, per channel
  integer high[0:3], rise[0:3], c, k;
  reg [3:0] old;
  task watch(input integer n);
    begin
      for (c = 0; c < 4; c = c + 1) begin high[c] = 0; rise[c] = 0; end
      for (k = 0; k < n; k = k + 1) begin
        old = pwm_out; @(negedge clk);
        for (c = 0; c < 4; c = c + 1) begin
          if (pwm_out[c] === 1'b1) high[c] = high[c] + 1;
          if (pwm_out[c] === 1'b1 && old[c] === 1'b0) rise[c] = rise[c] + 1;
        end
      end
    end
  endtask
  // wait for the first clock of a period: a rising edge of channel 0
  integer guard;
  task sync;
    begin
      guard = 0;
      while (pwm_out[0] !== 1'b0 && guard < 5000) begin @(negedge clk); guard = guard + 1; end
      while (pwm_out[0] !== 1'b1 && guard < 5000) begin @(negedge clk); guard = guard + 1; end
    end
  endtask

  reg ok;
  initial begin
    $display("");
    repeat (3) @(negedge clk); reset = 0; repeat (5) @(negedge clk);
    load(PERIOD); check(v === 50000, $sformatf("after reset: PERIOD = 50000 (got %0d)", v));
    load(ENABLE); check(v === 0 && pwm_out === 0 && pwm_en === 0, "after reset: ENABLE = 0, all pins 0");
    load(DUTY0); ok = (v === 0); load(DUTY3); check(ok && v === 0, "after reset: the duties are 0");

    // --- registers
    store(1, PERIOD, 1000); store(1, DUTY0, 250); store(1, DUTY1, 100); store(1, DUTY2, 900); store(1, DUTY3, 1);
    load(PERIOD); check(v === 1000, $sformatf("PERIOD reads back (got %0d)", v));
    load(DUTY0); ok = (v === 250); load(DUTY1); ok = ok & (v === 100); load(DUTY2); ok = ok & (v === 900); load(DUTY3);
    check(ok && v === 1, "DUTY0..3 read back, each its own value");
    store(0, DUTY0, 777); store(0, PERIOD, 777); store(0, ENABLE, 15); load(DUTY0);
    check(v === 250 && pwm_en === 0, "writes with sel = 0 change nothing");
    check(pwm_out === 0, "duties set, but not enabled: all pins 0");

    // --- one channel
    store(1, ENABLE, 1); check(pwm_en === 4'b0001, "ENABLE = 1: pwm_en = 0001");
    sync; watch(1000);
    check(high[0] == 250, $sformatf("PERIOD 1000, DUTY0 250: high for 250 of 1000 clocks (got %0d)", high[0]));
    watch(10000);
    check(high[0] == 2500 && rise[0] == 10, $sformatf("ten periods: 2500 clocks high, 10 pulses (got %0d, %0d)", high[0], rise[0]));
    check(high[1] + high[2] + high[3] == 0, "the other channels stay 0");

    // --- four channels, one counter
    store(1, ENABLE, 15); sync; ok = (pwm_out === 4'b1111); watch(1000);
    check(high[0] == 250 && high[1] == 100 && high[2] == 900 && high[3] == 1,
          $sformatf("four channels: high for 250, 100, 900, 1 clocks (got %0d, %0d, %0d, %0d)", high[0], high[1], high[2], high[3]));
    check(ok, "all four rise in the same clock: one shared counter");

    // --- both ends
    store(1, DUTY1, 0); store(1, DUTY2, 1000); store(1, DUTY3, 5000); sync; watch(3000);
    check(high[1] == 0, $sformatf("DUTY = 0: never on (%0d clocks high)", high[1]));
    check(high[2] == 3000, $sformatf("DUTY = PERIOD: always on, no gap (%0d of 3000 clocks high)", high[2]));
    check(high[3] == 3000, $sformatf("DUTY above PERIOD: always on too (%0d of 3000)", high[3]));

    // --- a new duty in the middle of a period
    store(1, DUTY0, 200); sync; sync; repeat (500) @(negedge clk);
    store(1, DUTY0, 900); watch(400);          // clocks 500 .. 900 of the old period
    check(high[0] == 0, $sformatf("DUTY0 200 -> 900 at clock 500: no second pulse in this period (%0d clocks high)", high[0]));
    load(DUTY0); check(v === 900, "... though DUTY0 already reads 900");
    sync; watch(1000); check(high[0] == 900, $sformatf("... the next period has the new value (got %0d)", high[0]));

    // --- a shorter period while the counter is already past it
    store(1, DUTY0, 50); sync; sync; repeat (500) @(negedge clk);
    store(1, PERIOD, 100); sync; watch(1000);
    check(high[0] == 500 && rise[0] == 9 + 1, $sformatf("PERIOD 1000 -> 100 at clock 500: ten periods of 100 follow (high %0d, pulses %0d)", high[0], rise[0]));

    // --- off, new values, on
    store(1, ENABLE, 4'b1110); check(pwm_out[0] === 0 && pwm_out[2] === 1, "one channel off: its pin is 0 at once, the others go on");
    store(1, ENABLE, 0); check(pwm_out === 0, "all off: all pins 0");
    store(1, PERIOD, 400); store(1, DUTY0, 300); repeat (3) @(negedge clk);
    store(1, ENABLE, 1); ok = (pwm_out[0] === 1); watch(399);
    check(ok && high[0] == 299, $sformatf("new values while off, then on: the first period already has them (high %0d of 400, want 300)", high[0] + ok));

    reset = 1; repeat (2) @(negedge clk); reset = 0; load(PERIOD); ok = (v === 50000); load(DUTY0);
    check(ok && v === 0 && pwm_en === 0 && pwm_out === 0, "reset: back to 50000, 0, all off");
    load(5'h08); check(v === 0, "an unused address reads 0");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end
  initial begin #20_000_000; $display("FAIL  timeout"); $finish; end
endmodule
