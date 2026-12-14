// tb_gpio.v - unit test for code/gpio.v (step 10a: OUT, IN, DIR)
//
//   module gpio #(parameter N = 32) (input clk, reset, sel, we, input [4:0] addr,
//                input [31:0] wdata, output reg [31:0] rdata,
//                input [N-1:0] pin_in, output [N-1:0] pin_out, output [N-1:0] pin_dir);
//
//   addr 0x00  OUT   read/write   pin_out = OUT                      reset value 0
//   addr 0x04  IN    read only    the level on pin_in, through a two flip-flop
//                                 synchroniser: a change shows up after 2 clock edges
//   addr 0x08  DIR   read/write   pin_dir = DIR, 1 = the pin drives  reset value 0
//   addr 0x0C, 0x10               IRQ_EN, IRQ_PEND: step 10b (not tested here)
//   other addresses read 0
//
// pin_out is OUT itself, not gated by DIR: fpga_top decides what each pin does with
// pin_out and pin_dir. IN never looks at OUT or DIR.
// The testbench drives sel/we/addr/wdata like the SoC does for one store or load
// (exactly like tb_timer.v). The SoC will put the GPIO at 0x1000_3000.
//
// Run:  make test-gpio        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_gpio;
  reg         clk = 0, reset = 1;
  reg         sel = 0, we = 0;
  reg  [4:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  reg  [31:0] pin_in = 0;
  wire [31:0] pin_out, pin_dir;

  always #5 clk = ~clk;

  gpio dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata),
           .rdata(rdata), .pin_in(pin_in), .pin_out(pin_out), .pin_dir(pin_dir));

  integer pass = 0, fail = 0;
  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  task store(input [4:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; addr = 5'h0; wdata = 32'hx;
    end
  endtask
  task load(input [4:0] a, output [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 0; addr = a;
      #1 d = rdata;                                   // combinational read, like the timer
      @(negedge clk); sel = 0;
    end
  endtask
  task check(input [4:0] a, input [31:0] want, input string what);
    reg [31:0] got;
    begin
      load(a, got);
      if (got === want) ok(what);
      else bad($sformatf("%0s: read 0x%02h = %h, expected %h", what, a, got, want));
    end
  endtask

  reg [31:0] v0, v1, v2;

  initial begin
    repeat (3) @(negedge clk);
    reset = 0;

    // ---- 1. after reset ----
    check(5'h00, 32'h0, "OUT resets to 0");
    check(5'h08, 32'h0, "DIR resets to 0 (every pin an input: nothing driven)");
    if (pin_out === 32'h0 && pin_dir === 32'h0) ok("pin_out and pin_dir are 0 after reset");
    else bad($sformatf("after reset pin_out = %h, pin_dir = %h, expected 0 and 0", pin_out, pin_dir));

    // ---- 2. OUT ----
    store(5'h00, 32'hA5A5_1234);
    check(5'h00, 32'hA5A5_1234, "OUT reads back what was written (all 32 bits)");
    if (pin_out === 32'hA5A5_1234) ok("pin_out = OUT");
    else bad($sformatf("pin_out = %h after OUT = a5a51234", pin_out));

    // ---- 3. DIR ----
    store(5'h08, 32'h0000_FF00);
    check(5'h08, 32'h0000_FF00, "DIR reads back what was written");
    if (pin_dir === 32'h0000_FF00) ok("pin_dir = DIR");
    else bad($sformatf("pin_dir = %h after DIR = 0000ff00", pin_dir));
    if (pin_out === 32'hA5A5_1234) ok("pin_out is OUT itself, not gated by DIR");
    else bad($sformatf("pin_out = %h after the DIR write, expected a5a51234 (do not AND it with DIR)", pin_out));

    // ---- 4. writes that must change nothing ----
    @(negedge clk); sel = 0; we = 1; addr = 5'h00; wdata = 32'hFFFF_FFFF;   // another device's store
    @(negedge clk); we = 0; wdata = 32'hx;
    check(5'h00, 32'hA5A5_1234, "a write with sel = 0 is ignored (it was for another device)");
    store(5'h04, 32'hFFFF_FFFF);
    check(5'h00, 32'hA5A5_1234, "IN is read only: a write to 0x04 leaves OUT alone");
    check(5'h08, 32'h0000_FF00, "IN is read only: a write to 0x04 leaves DIR alone");
    load(5'h00, v0);
    check(5'h00, 32'hA5A5_1234, "a load (sel = 1, we = 0) changes nothing");

    // ---- 5. IN: two flip-flops between the pin and the bus ----
    @(negedge clk); pin_in = 32'hDEAD_BEEF; sel = 1; we = 0; addr = 5'h04;
    #1 v0 = rdata;            // 0 clock edges after the change
    @(negedge clk); #1 v1 = rdata;    // 1 edge
    @(negedge clk); #1 v2 = rdata;    // 2 edges
    @(negedge clk); sel = 0;
    if (v0 === 32'h0 && v1 === 32'h0) ok("IN does not see a pin change after 0 or 1 clock edges (synchroniser)");
    else if (v0 !== 32'h0) bad($sformatf("IN = %h at once: pin_in goes straight to rdata, without the two flip-flops", v0));
    else bad($sformatf("IN = %h after one clock edge: only one flip-flop? Q2 says two", v1));
    if (v2 === 32'hDEAD_BEEF) ok("IN shows the pin level after 2 clock edges, all 32 bits");
    else bad($sformatf("IN = %h after 2 clock edges, expected deadbeef", v2));

    pin_in = 32'h1234_5678;
    repeat (2) @(negedge clk);
    check(5'h04, 32'h1234_5678, "IN follows the pins to a new value");

    // ---- 6. IN does not depend on OUT or DIR ----
    store(5'h08, 32'hFFFF_FFFF);
    store(5'h00, 32'h0F0F_0F0F);
    check(5'h04, 32'h1234_5678, "IN is the pins, whatever OUT and DIR hold");

    // ---- 7. addresses without a register ----
    check(5'h14, 32'h0, "address 0x14 reads 0");
    check(5'h1C, 32'h0, "address 0x1C reads 0");

    // ---- 8. reset in the middle ----
    @(negedge clk); reset = 1; @(negedge clk); reset = 0;
    if (pin_out === 32'h0 && pin_dir === 32'h0) ok("reset clears OUT and DIR: the pins stop driving");
    else bad($sformatf("after a second reset pin_out = %h, pin_dir = %h", pin_out, pin_dir));

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end

  initial begin #200000; $display("TIMEOUT"); $finish; end
endmodule
