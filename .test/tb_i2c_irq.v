// tb_i2c_irq.v - unit test for the done interrupt of code/i2c.v (step 13a-1)
//
//   new port:      output irq
//   new register:  addr 0xC  IRQ   bit 0 IE    read and write: 1 = tell the CPU when a command ends
//                                  bit 1 DONE  read: a command has ended. Write 1 to clear
//   irq = DONE and IE. A new command clears DONE. If a clear and the end of a command fall
//   into the same clock, DONE stays 1 (set wins).
//
// The commands themselves are tested in tb_i2c.v.
// Run:  make test-i2c-irq        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_i2c_irq;
  localparam START = 0, STOP = 1, WRITE = 2, READ = 3, ACK = 4;
  localparam DATA = 4'h0, STATUS = 4'h4, CMD = 4'h8, IRQ = 4'hC;
  localparam IE = 1, DONE = 2;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        scl_o, sda_o, irq;
  tri1        scl, sda;                        // the pull-up resistors

  always #10 clk = ~clk;                       // 50 MHz

  i2c #(.QUARTER(5)) dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr),
      .wdata(wdata), .rdata(rdata), .scl_o(scl_o), .sda_o(sda_o), .sda_i(sda), .irq(irq));
  assign scl = (scl_o === 1'b0) ? 1'b0 : 1'bz;
  assign sda = (sda_o === 1'b0) ? 1'b0 : 1'bz;
  mpu6050 #(.T_DO(30.0)) mpu(.scl(scl), .sda(sda));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask

  integer cyc = 0, rises = 0;                  // clock edges; how often irq went 0 -> 1
  reg     irq_d = 0;
  always @(negedge clk) begin
    cyc = cyc + 1;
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
  task wait_idle;                              // poll BUSY, then a few clocks for DONE
    begin
      polls = 0; load(STATUS);
      while (v[0] !== 1'b0 && polls < 2000) begin polls = polls + 1; load(STATUS); end
      repeat (4) @(negedge clk);
    end
  endtask
  task command(input [31:0] c); begin store(1, CMD, c); wait_idle; end endtask
  // start a WRITE of 0xD0 and wait n clock cycles after the store
  task write_and_wait(input integer n);
    begin store(1, CMD, WRITE); repeat (n) @(negedge clk); end
  endtask

  integer len, k, seen;
  initial begin
    $display("");
    repeat (3) @(negedge clk); reset = 0;
    repeat (20) @(negedge clk);
    load(IRQ);    check(v === 0 && irq === 0, $sformatf("after reset, nothing sent yet: IRQ = 0, irq = 0 (got %h, irq %b)", v, irq));

    // --- IE = 0: remembered, but silent
    store(1, CMD, START); repeat (3) @(negedge clk);
    load(IRQ);    check(v === 0, $sformatf("while START runs: DONE = 0 (IRQ = %h)", v));
    wait_idle; load(IRQ);
    check(v === DONE, $sformatf("IE = 0, START ended: DONE = 1 (IRQ = %h, want 2)", v));
    check(irq === 0 && rises == 0, "IE = 0: irq stays 0");
    load(IRQ);    check(v === DONE, "reading IRQ does not clear DONE");
    load(STATUS); check(v[31:2] === 0, $sformatf("STATUS has no new bits (got %h)", v));

    // --- a new command clears the old DONE
    store(1, DATA, 8'hD0); store(1, CMD, WRITE); load(IRQ);
    check(v === 0, $sformatf("a new command clears the old DONE (IRQ = %h)", v));
    wait_idle;

    // --- the clear
    load(IRQ); store(0, IRQ, DONE); load(IRQ);
    check(v === DONE, "a clear with sel = 0 is for another device: DONE stays 1");
    store(1, STATUS, DONE); load(IRQ); check(v === DONE, "a write to STATUS does not clear DONE");
    store(1, IRQ, 0); load(IRQ);
    check(v === DONE, $sformatf("writing 0 to IRQ does not clear DONE (IRQ = %h, want 2)", v));
    store(1, IRQ, IE); load(IRQ);
    check(v === (IE | DONE) && irq === 1, $sformatf("IE = 1 while DONE = 1: irq rises (IRQ = %h, irq %b)", v, irq));
    store(1, IRQ, IE | DONE); load(IRQ);
    check(v === IE && irq === 0, $sformatf("writing 1 to DONE clears it, IE stays (IRQ = %h, irq %b)", v, irq));

    // --- IE = 1: exactly one interrupt per command
    rises = 0; repeat (300) @(negedge clk);
    check(rises == 0 && irq === 0, "idle after the clear: irq stays 0 for 300 clocks");
    command(WRITE);
    check(irq === 1 && rises == 1, $sformatf("one WRITE: irq rises once (%0d times)", rises));
    repeat (100) @(negedge clk); check(irq === 1, "irq stays 1 until it is cleared");
    store(1, IRQ, IE | DONE); @(negedge clk);
    rises = 0;
    for (k = 0; k < 5; k = k + 1) begin command(WRITE); store(1, IRQ, IE | DONE); @(negedge clk); end
    check(rises == 5, $sformatf("5 WRITEs, each one cleared: 5 interrupts (got %0d)", rises));

    // --- set wins over clear. len = clocks from the store until irq is 1
    store(1, CMD, WRITE); len = 0;
    while (irq !== 1'b1 && len < 2000) begin @(negedge clk); len = len + 1; end
    store(1, IRQ, IE | DONE); repeat (5) @(negedge clk);
    write_and_wait(len - 1);                   // the next clock edge sets DONE
    sel = 1; we = 1; addr = IRQ; wdata = IE | DONE; @(negedge clk); sel = 0; we = 0;
    check(len < 2000 && irq === 1, "clear in the same clock in which DONE is set: DONE = 1, set wins");
    repeat (20) @(negedge clk); check(irq === 1, "... and it is not lost afterwards");
    write_and_wait(len);                       // DONE is 1 now: this edge only clears
    sel = 1; we = 1; addr = IRQ; wdata = IE | DONE; @(negedge clk); sel = 0; we = 0;
    check(irq === 0, "clear one clock later: DONE = 0");

    // --- switch the interrupt off again
    store(1, IRQ, 0); command(WRITE); load(IRQ);
    check(irq === 0 && v === DONE, $sformatf("IE = 0 again: silent, DONE = 1 (IRQ = %h)", v));

    // --- a CMD while BUSY is ignored: still only one DONE
    store(1, IRQ, IE | DONE); repeat (3) @(negedge clk); rises = 0;
    store(1, CMD, WRITE); repeat (30) @(negedge clk); store(1, CMD, STOP); wait_idle;
    check(rises == 1, $sformatf("a CMD while BUSY is ignored: one interrupt (got %0d)", rises));
    store(1, IRQ, IE | DONE); command(STOP);
    check(irq === 1, "STOP ends with an interrupt too");

    reset = 1; repeat (2) @(negedge clk); reset = 0; @(negedge clk); load(IRQ);
    check(v === 0 && irq === 0, "reset clears IE and DONE");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end
  initial begin #5_000_000; $display("FAIL  timeout"); $finish; end
endmodule
