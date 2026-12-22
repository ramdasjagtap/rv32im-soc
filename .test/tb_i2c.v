// tb_i2c.v - unit test for code/i2c.v: i2c_master behind registers (step 12b)
//
//   module i2c #(parameter QUARTER = 125) (
//       input clk, reset, sel, we, input [3:0] addr, input [31:0] wdata, output reg [31:0] rdata,
//       output scl_o, sda_o, input sda_i);
//
//   addr 0x0  DATA    write: the byte the next WRITE sends (kept in a register)
//                     read:  dout, the byte received by the last READ
//   addr 0x4  STATUS  read: bit 0 BUSY, bit 1 NACK
//   addr 0x8  CMD     write: starts a command. bits 1:0 = 0 START, 1 STOP, 2 WRITE, 3 READ
//                     bit 2 = ack, for READ: 1 = more bytes, 0 = that was the last
//                     (i2c_master ignores it while BUSY). Reads 0
//
// The I2C signals themselves are tested in tb_i2c_master.v; here only the registers.
// Run:  make test-i2c        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_i2c;
  localparam START = 0, STOP = 1, WRITE = 2, READ = 3, ACK = 4;
  localparam DATA = 4'h0, STATUS = 4'h4, CMD = 4'h8;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [3:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata;
  wire        scl_o, sda_o;
  tri1        scl, sda;                        // the pull-up resistors

  always #10 clk = ~clk;                       // 50 MHz

  i2c #(.QUARTER(5)) dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr),
      .wdata(wdata), .rdata(rdata), .scl_o(scl_o), .sda_o(sda_o), .sda_i(sda));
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
  reg     nack;
  task command(input [31:0] c);                // write CMD, then poll BUSY like C code will
    begin
      store(1, CMD, c); polls = 0; load(STATUS);
      while (v[0] !== 1'b0 && polls < 2000) begin polls = polls + 1; load(STATUS); end
      nack = v[1];
    end
  endtask
  task send(input [7:0] b); begin store(1, DATA, {24'hABCDEF, b}); command(WRITE); end endtask

  integer k, wrong, n0, n1;
  reg [111:0] want = 112'h0100_FF00_4000_F0B0_0010_FFF0_0000;
  initial begin
    $display("");
    repeat (3) @(negedge clk); reset = 0;
    load(STATUS); check(v === 0, $sformatf("reset: STATUS = 0 (got %h)", v));
    load(CMD);    check(v === 0, $sformatf("CMD reads 0 (got %h)", v));
    check(scl === 1 && sda === 1, "reset: both lines let go");

    store(1, DATA, 32'hD0); store(1, STATUS, START); repeat (10) @(negedge clk);
    load(STATUS); check(v[0] === 0 && mpu.n_start == 0, "a write to DATA or STATUS starts nothing");
    store(0, CMD, START); repeat (10) @(negedge clk);
    load(STATUS); check(v[0] === 0 && scl === 1, "a write to CMD with sel = 0 starts nothing");
    load(CMD); repeat (10) @(negedge clk);
    load(STATUS); check(v[0] === 0 && scl === 1, "a read of CMD (we = 0) starts nothing");

    store(1, CMD, START); load(STATUS);
    check(v === 1, $sformatf("STATUS right after CMD = START: BUSY = 1 (got %h)", v));
    polls = 0; while (v[0] !== 1'b0 && polls < 2000) begin polls = polls + 1; load(STATUS); end
    check(v[0] === 0 && mpu.n_start == 1, "then BUSY = 0, and the device saw 1 START");

    send(8'hD0); check(mpu.sh === 8'hD0 && nack === 0, $sformatf("DATA = D0, CMD = WRITE: the device got D0 (%h), NACK = 0", mpu.sh));
    store(1, DATA, 8'h75); store(0, DATA, 8'h11);
    command(WRITE);
    check(mpu.sh === 8'h75, $sformatf("DATA is not changed by a write with sel = 0 (sent %h, want 75)", mpu.sh));
    command(START); send(8'hD1); command(READ);
    load(DATA); check(v === 32'h68, $sformatf("CMD = READ: DATA = 00000068, WHO_AM_I (got %h)", v));
    load(STATUS); check(v === 2, $sformatf("STATUS after READ without ack = 2: NACK in bit 1 (got %h)", v));
    command(STOP); check(mpu.n_stop == 1 && scl === 1 && sda === 1, "CMD = STOP: the device saw 1 STOP, lines let go");

    command(START); send(8'hA0); check(nack === 1, "address 0x50, nobody there: NACK = 1"); command(STOP);

    command(START); send(8'hD0); send(8'h6B); send(8'h00); command(STOP);
    check(mpu.regs[7'h6B] === 0, "three WRITEs: register 6B = 00, the MPU6050 is awake");
    command(START); send(8'hD0); send(8'h3B); command(START); send(8'hD1);
    wrong = 0; n1 = 0;
    for (k = 0; k < 14; k = k + 1) begin
      command(k != 13 ? READ | ACK : READ);
      if (mpu.master_ack !== (k != 13)) n1 = n1 + 1;
      load(DATA); if (v !== {24'h0, want[8*(13-k) +: 8]}) wrong = wrong + 1;
    end
    command(STOP);
    check(n1 == 0, $sformatf("bit 2 of CMD is the ack: 13 ACKs, then a NACK (%0d wrong)", n1));
    check(wrong == 0, $sformatf("14 READs from register 3B (%0d wrong)", wrong));

    n0 = mpu.n_start; n1 = mpu.n_stop;
    command(START); store(1, DATA, 8'hD0); store(1, CMD, WRITE); store(1, CMD, STOP);
    polls = 0; load(STATUS); while (v[0] !== 1'b0 && polls < 2000) begin polls = polls + 1; load(STATUS); end
    repeat (50) @(negedge clk);
    check(mpu.n_start == n0 + 1 && mpu.n_stop == n1 && v === 0, "CMD while BUSY is ignored");
    command(STOP);
    check(mpu.n_fight == 0 && mpu.n_timing == 0 && mpu.n_bad_stop == 0, "no I2C errors the whole time");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end
  initial begin #5_000_000; $display("FAIL  timeout"); $finish; end
endmodule
