// tb_gpio.v - unit test for code/gpio.v (step 10a: OUT, IN, DIR; 10a+: OUT_SET, OUT_CLR, OUT_TGL;
//             10b: IRQ_EN, IRQ_PEND, irq; 10b-4: DEBOUNCE)
//
//   module gpio #(parameter N = 32, parameter DB_TICK = 50000)
//               (input clk, reset, sel, we, input [5:0] addr,
//                input [31:0] wdata, output reg [31:0] rdata,
//                input [N-1:0] pin_in, output [N-1:0] pin_out, output [N-1:0] pin_dir,
//                output irq);
//
//   addr 0x00  OUT   read/write   pin_out = OUT                      reset value 0
//   addr 0x04  IN    read only    the level on pin_in, through a two flip-flop
//                                 synchroniser: a change shows up after 2 clock edges
//   addr 0x08  DIR   read/write   pin_dir = DIR, 1 = the pin drives  reset value 0
//   addr 0x0C  IRQ_EN   read/write   1 = a rising edge (0 -> 1) on this pin interrupts   reset 0
//   addr 0x10  IRQ_PEND read, write 1 to clear (W1C)                                     reset 0
//              a bit becomes 1 on a rising edge of the SYNCHRONISED input (in_s, never pin_in
//              or the first flip-flop) while its IRQ_EN bit is 1, and stays 1 until software
//              writes 1 to it. Writing 0 changes nothing. A pin held at 1 is ONE edge: after the
//              clear it stays 0. If an edge and a clear of the same bit meet in one clock cycle,
//              the edge wins (a press is never lost). Disabling IRQ_EN keeps the PEND bit.
//   irq = 1 while any bit is pending AND enabled: |(IRQ_PEND & IRQ_EN)
//   addr 0x14  OUT_SET  write only   OUT <= OUT |  wdata   (1 = set this bit,    0 = leave it)
//   addr 0x18  OUT_CLR  write only   OUT <= OUT & ~wdata   (1 = clear this bit,  0 = leave it)
//   addr 0x1C  OUT_TGL  write only   OUT <= OUT ^  wdata   (1 = toggle this bit, 0 = leave it)
//              (10a+: one store changes some bits of OUT and leaves the others alone, so an
//              interrupt between a load and a store can no longer undo a change)
//   addr 0x20  DEBOUNCE read/write   1 = this pin is debounced                          reset 0
//              (10b-4: the address needs 6 bits now; 0x20 must not reach OUT at 0x00)
//              Every DB_TICK clock cycles the synchronised input is sampled; a debounced pin
//              takes a new level only when the last 3 samples agree (all 1 or all 0), otherwise
//              it keeps its old level. IN and the edge detector (IRQ_PEND) see the debounced
//              level on pins with DEBOUNCE = 1, and the plain synchronised level on the others.
//              This test uses DB_TICK = 4; the SoC keeps the default 50000 (1 ms at 50 MHz).
//   0x14, 0x18, 0x1C and every other address without a register read 0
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
  reg  [5:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  reg  [31:0] pin_in = 0;
  wire [31:0] pin_out, pin_dir;
  wire        irq;

  always #5 clk = ~clk;

  localparam integer T = 4;          // DB_TICK for this test: a sample every 4 cycles

  gpio #(.N(32), .DB_TICK(T)) dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata),
           .rdata(rdata), .pin_in(pin_in), .pin_out(pin_out), .pin_dir(pin_dir), .irq(irq));

  integer pass = 0, fail = 0;
  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  task store(input [5:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; addr = 5'h0; wdata = 32'hx;
    end
  endtask
  task load(input [5:0] a, output [31:0] d);
    begin
      @(negedge clk); sel = 1; we = 0; addr = a;
      #1 d = rdata;                                   // combinational read, like the timer
      @(negedge clk); sel = 0;
    end
  endtask
  task check(input [5:0] a, input [31:0] want, input string what);
    reg [31:0] got;
    begin
      load(a, got);
      if (got === want) ok(what);
      else bad($sformatf("%0s: read 0x%02h = %h, expected %h", what, a, got, want));
    end
  endtask

  reg [31:0] v0, v1, v2;
  integer lat;

  // watch IN bit b for n cycles (a load from 0x04 held on the bus): count its changes
  integer rises, falls, t_rise, t_fall;
  task watch(input integer n, input integer b);
    integer k;
    reg last, now;
    begin
      sel = 1; we = 0; addr = 6'h04; #1 last = rdata[b];
      rises = 0; falls = 0; t_rise = -1; t_fall = -1;
      for (k = 1; k <= n; k = k + 1) begin
        @(negedge clk); #1 now = rdata[b];
        if (now && !last) begin rises = rises + 1; if (t_rise < 0) t_rise = k; end
        if (!now && last) begin falls = falls + 1; if (t_fall < 0) t_fall = k; end
        last = now;
      end
      sel = 0;
    end
  endtask
  // contact bounce on pin b: 7 cycles of chatter (shorter than 2 samples), then `level`
  task chatter(input integer b, input level);
    begin
      pin_in[b] = level;  @(negedge clk);  pin_in[b] = ~level; @(negedge clk);
      pin_in[b] = level;  @(negedge clk);  @(negedge clk);     pin_in[b] = ~level;
      @(negedge clk);     pin_in[b] = level; @(negedge clk);   pin_in[b] = ~level;
      @(negedge clk);     pin_in[b] = level;                   // stable from here
    end
  endtask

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

    // ---- 7. 10a+: OUT_SET, OUT_CLR, OUT_TGL change only the bits that are 1 ----
    store(5'h00, 32'h0000_00F0);
    store(5'h14, 32'h0000_0F01);
    check(5'h00, 32'h0000_0FF1, "OUT_SET (0x14) sets the 1 bits and leaves the others: f0 | f01 = ff1");
    if (pin_out === 32'h0000_0FF1) ok("pin_out follows OUT_SET");
    else bad($sformatf("pin_out = %h after OUT_SET, expected 00000ff1", pin_out));
    store(5'h14, 32'h0);
    check(5'h00, 32'h0000_0FF1, "OUT_SET with 0 changes nothing");
    store(5'h18, 32'h0000_00F1);
    check(5'h00, 32'h0000_0F00, "OUT_CLR (0x18) clears the 1 bits and leaves the others: ff1 & ~f1 = f00");
    store(5'h18, 32'h0000_000F);
    check(5'h00, 32'h0000_0F00, "OUT_CLR of bits that are already 0 changes nothing");
    store(5'h1C, 32'h0000_0101);
    check(5'h00, 32'h0000_0E01, "OUT_TGL (0x1C) flips the 1 bits: f00 ^ 101 = e01");
    store(5'h1C, 32'h0000_0101);
    check(5'h00, 32'h0000_0F00, "OUT_TGL twice gives the old value back");
    store(5'h14, 32'h8000_0000);
    check(5'h00, 32'h8000_0F00, "OUT_SET reaches bit 31");
    store(5'h18, 32'h8000_0000);
    check(5'h00, 32'h0000_0F00, "OUT_CLR reaches bit 31");
    check(5'h14, 32'h0, "OUT_SET is write only: reads 0");
    check(5'h18, 32'h0, "OUT_CLR is write only: reads 0");
    check(5'h1C, 32'h0, "OUT_TGL is write only: reads 0");
    check(5'h08, 32'hFFFF_FFFF, "OUT_SET / OUT_CLR / OUT_TGL leave DIR alone");
    @(negedge clk); sel = 1; we = 0; addr = 5'h14; wdata = 32'hFFFF_FFFF;   // a LOAD from OUT_SET
    @(negedge clk); sel = 0; wdata = 32'hx;
    @(negedge clk); sel = 0; we = 1; addr = 5'h18; wdata = 32'hFFFF_FFFF;   // a store for another device
    @(negedge clk); we = 0; wdata = 32'hx;
    check(5'h00, 32'h0000_0F00, "only a store with sel = 1 changes OUT (not a load, not another device)");

    // ---- 8. 10b: IRQ_EN, IRQ_PEND, irq ----
    pin_in = 0; repeat (5) @(negedge clk);
    check(5'h0C, 32'h0, "IRQ_EN is 0 after reset");
    check(5'h10, 32'h0, "IRQ_PEND is 0: the pin changes above happened with IRQ_EN = 0");
    if (irq === 1'b0) ok("irq is 0"); else bad($sformatf("irq = %b with nothing enabled", irq));
    store(5'h0C, 32'h0000_0005);
    check(5'h0C, 32'h0000_0005, "IRQ_EN reads back (pins 0 and 2 enabled)");

    // a rising edge on pin 0: how many clock edges until IRQ_PEND shows it?
    @(negedge clk); pin_in = 32'h1; sel = 1; we = 0; addr = 5'h10;
    lat = 0; v0 = 0;
    while (lat < 8 && v0[0] !== 1'b1) begin @(negedge clk); lat = lat + 1; #1 v0 = rdata; end
    @(negedge clk); sel = 0;
    if (lat >= 3 && lat <= 4) ok($sformatf("a rising edge sets IRQ_PEND bit 0 after %0d clock edges (2 synchroniser + edge)", lat));
    else if (lat < 3) bad($sformatf("IRQ_PEND set after only %0d clock edges: take the edge from the 2nd flip-flop (in_s), not pin_in or in_s0", lat));
    else bad("a rising edge on an enabled pin never set IRQ_PEND (waited 8 clock edges)");
    if (irq === 1'b1) ok("irq = 1 while bit 0 is pending and enabled");
    else bad($sformatf("irq = %b with IRQ_PEND bit 0 = 1 and IRQ_EN bit 0 = 1", irq));

    store(5'h10, 32'h0000_0001);
    repeat (5) @(negedge clk);
    check(5'h10, 32'h0, "W1C: writing 1 clears bit 0, and it STAYS 0 while the pin is held at 1 (one press, one edge)");
    if (irq === 1'b0) ok("irq = 0 after the clear"); else bad("irq stays 1 after IRQ_PEND was cleared");
    pin_in = 32'h0; repeat (5) @(negedge clk);
    check(5'h10, 32'h0, "a falling edge (release, 1 -> 0) is not counted");

    pin_in = 32'h5; repeat (5) @(negedge clk);
    check(5'h10, 32'h0000_0005, "two enabled pins rise: both bits pending");
    store(5'h10, 32'h0000_0001);
    check(5'h10, 32'h0000_0004, "W1C clears only the bits written as 1");
    if (irq === 1'b1) ok("irq stays 1 while bit 2 is still pending"); else bad("irq dropped with bit 2 still pending");
    store(5'h10, 32'h0);
    check(5'h10, 32'h0000_0004, "writing 0 to IRQ_PEND changes nothing");
    store(5'h0C, 32'h0000_0001);
    check(5'h10, 32'h0000_0004, "disabling pin 2 keeps its IRQ_PEND bit");
    if (irq === 1'b0) ok("irq = 0: the pending bit 2 is no longer enabled"); else bad("irq = 1 from a pending bit whose IRQ_EN is 0");
    store(5'h0C, 32'h0000_0005);
    if (irq === 1'b1) ok("enabling pin 2 again: irq = 1 at once"); else bad("irq = 0 with bit 2 pending and enabled again");
    store(5'h10, 32'h0000_0004);

    pin_in = 32'h7; repeat (5) @(negedge clk);           // pin 1 rises, IRQ_EN bit 1 = 0
    check(5'h10, 32'h0, "a rising edge on a pin with IRQ_EN = 0 is not recorded");

    // an edge and a clear of the same bit in the same clock cycle: the edge must win
    pin_in = 32'h6; repeat (5) @(negedge clk);           // pin 0 low again
    @(negedge clk); pin_in = 32'h7;                      // pin 0 rises: PEND sets at clock edge number lat
    repeat (lat - 1) @(negedge clk);
    sel = 1; we = 1; addr = 5'h10; wdata = 32'h1;        // ...and the clear is on that same edge
    @(negedge clk); sel = 0; we = 0; wdata = 32'hx;
    check(5'h10, 32'h0000_0001, "an edge and a W1C of the same bit in one cycle: the edge wins (no press lost)");
    store(5'h10, 32'h1);

    // ---- 10. DEBOUNCE (10b-4) ----
    pin_in = 0; repeat (8 * T) @(negedge clk);
    store(6'h10, 32'hFFFF_FFFF);                         // no old pending bits
    check(6'h20, 32'h0, "DEBOUNCE is 0 until written");
    store(6'h00, 32'hA5A5_0000);
    store(6'h20, 32'h0000_0001);                         // debounce pin 0 only
    check(6'h20, 32'h0000_0001, "DEBOUNCE (0x20) reads back");
    check(6'h00, 32'hA5A5_0000, "writing DEBOUNCE (0x20) leaves OUT (0x00) alone: addr has 6 bits, 0x20 is not 0x00");
    store(6'h00, 32'h0);
    check(6'h20, 32'h0000_0001, "writing OUT (0x00) leaves DEBOUNCE alone");
    store(6'h0C, 32'h0000_0003);                         // IRQ_EN pins 0 and 1
    repeat (8 * T) @(negedge clk);                       // the samples settle at 0

    // a glitch 2*T cycles long (it always catches 2 samples) on the debounced pin
    @(negedge clk);
    fork
      watch(10 * T, 0);
      begin pin_in[0] = 1; repeat (2 * T) @(negedge clk); pin_in[0] = 0; end
    join
    if (rises == 0) ok($sformatf("a %0d-cycle glitch (2 samples) on a debounced pin never reaches IN: 3 samples must agree", 2 * T));
    else bad($sformatf("a %0d-cycle glitch (2 samples, one sample every %0d cycles) on a debounced pin reached IN (%0d rising edges): 3 samples must agree", 2 * T, T, rises));
    check(6'h10, 32'h0, "... and sets no IRQ_PEND bit");

    // a press: 7 cycles of chatter, then 1
    @(negedge clk);
    fork
      watch(10 * T, 0);
      chatter(0, 1'b1);
    join
    if (rises == 1 && falls == 0) ok("a bouncing press: IN rises exactly ONCE");
    else bad($sformatf("a bouncing press: IN rose %0d times and fell %0d times, expected 1 and 0", rises, falls));
    if (t_rise >= 7 + 2 * T && t_rise <= 7 + 4 * T + 4)
      ok($sformatf("... %0d cycles after the chatter began: the level was checked over 3 samples", t_rise));
    else if (t_rise >= 0)
      bad($sformatf("IN rose %0d cycles after the chatter began; expected %0d..%0d (the chatter ends at 7, then 3 samples %0d cycles apart)",
                    t_rise, 7 + 2 * T, 7 + 4 * T + 4, T));
    check(6'h10, 32'h0000_0001, "... and sets IRQ_PEND bit 0: one press, one edge");
    store(6'h10, 32'h1);

    // while held: a 2*T-cycle drop to 0 (a shaky contact) must not look like release + press
    @(negedge clk);
    fork
      watch(10 * T, 0);
      begin pin_in[0] = 0; repeat (2 * T) @(negedge clk); pin_in[0] = 1; end
    join
    if (falls == 0 && rises == 0) ok($sformatf("while held: a %0d-cycle drop to 0 is filtered too (a new level needs 3 agreeing samples, 0 as well as 1)", 2 * T));
    else bad($sformatf("while held: a %0d-cycle drop to 0 made IN fall %0d and rise %0d times: a debounced pin must keep its level until 3 samples agree", 2 * T, falls, rises));
    check(6'h10, 32'h0, "... and sets no IRQ_PEND bit");

    // the release: chatter again, then 0
    store(6'h10, 32'hFFFF_FFFF);
    @(negedge clk);
    fork
      watch(10 * T, 0);
      chatter(0, 1'b0);
    join
    if (falls == 1 && rises == 0) ok("a bouncing release: IN falls exactly once and never rises again");
    else bad($sformatf("a bouncing release: IN fell %0d times and rose %0d times, expected 1 and 0", falls, rises));
    check(6'h10, 32'h0, "... and sets no IRQ_PEND bit (the release bounce counted 5 presses before 10b-4)");

    // a pin with DEBOUNCE = 0 stays fast: a 2-cycle pulse on pin 1
    store(6'h10, 32'hFFFF_FFFF);
    @(negedge clk);
    fork
      watch(6, 1);
      begin pin_in[1] = 1; repeat (2) @(negedge clk); pin_in[1] = 0; end
    join
    if (rises == 1 && falls == 1 && t_rise <= 3) ok("a pin with DEBOUNCE = 0 is not filtered: a 2-cycle pulse shows up in IN at once");
    else bad($sformatf("a 2-cycle pulse on pin 1 (DEBOUNCE = 0): %0d rises (first after %0d cycles), %0d falls; expected 1 at <= 3, and 1", rises, t_rise, falls));
    check(6'h10, 32'h0000_0002, "... and its edge sets IRQ_PEND bit 1");
    store(6'h10, 32'h2);
    store(6'h0C, 32'h0);

    // ---- 9. reset in the middle ----
    @(negedge clk); reset = 1; @(negedge clk); reset = 0;
    if (pin_out === 32'h0 && pin_dir === 32'h0) ok("reset clears OUT and DIR: the pins stop driving");
    else bad($sformatf("after a second reset pin_out = %h, pin_dir = %h", pin_out, pin_dir));
    check(5'h0C, 32'h0, "reset clears IRQ_EN");
    check(5'h10, 32'h0, "reset clears IRQ_PEND");
    check(6'h20, 32'h0, "reset clears DEBOUNCE");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end

  initial begin #200000; $display("TIMEOUT"); $finish; end
endmodule
