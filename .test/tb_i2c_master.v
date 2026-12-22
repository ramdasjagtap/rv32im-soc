// tb_i2c_master.v - unit test for code/i2c_master.v, the plain I2C master (step 12a)
// No registers and no CPU bus here: the testbench drives the ports directly, like tb_uart_tx.
//
//   module i2c_master #(parameter QUARTER = 125) (
//       input clk, reset,
//       input start, input [1:0] cmd,          start = 1 for one cycle: run cmd (ignored while busy)
//       input [7:0] data,                    WRITE: the byte to send
//       input ack,                          READ: 1 = answer ACK (more bytes), 0 = NACK (last)
//       output busy, output [7:0] dout,     dout: the byte received by a READ
//       output nack,                        after a WRITE: 1 = no device answered
//       output reg scl_o, sda_o, input sda_i);
//
//   cmd: 0 START, 1 STOP, 2 WRITE, 3 READ
//   QUARTER = clock cycles in a quarter of a bit. 125 at 50 MHz: 500 cycles per bit = 100 kHz
//   scl_o, sda_o: 0 = pull the line low, 1 = let it go
//
//   quarter     0 1 2 3
//   START  SCL  0 1 1 0    SDA 1 1 0 0
//   STOP   SCL  0 1 1 1    SDA 0 0 1 1
//   a bit  SCL  0 1 1 0    SDA stable; sampled at the end of quarter 2
//   between commands the lines stay as quarter 3 left them: both 1 after STOP, SCL 0 after the rest
//
// Three parts, one per step. +part=N runs parts 1..N (default: all).
//   part 1  START and STOP      part 2  WRITE and the ACK      part 3  READ
//
// Run:  make test-i2c-master I2C_PART=1        PASS / FAIL with what happened
`timescale 1ns/1ps

module tb_i2c_master;
  localparam Q = 5;                            // short quarters: 100 ns
  localparam START = 2'd0, STOP = 2'd1, WRITE = 2'd2, READ = 2'd3;

  reg        clk = 0, reset = 1, start = 0, ack = 0;
  reg  [1:0] cmd = 0;
  reg  [7:0] data = 0;
  wire       busy, nack, scl_o, sda_o;
  wire [7:0] dout;
  tri1       scl, sda;                         // the pull-up resistors

  always #10 clk = ~clk;                       // 50 MHz

  i2c_master #(.QUARTER(Q)) dut(.clk(clk), .reset(reset), .start(start), .cmd(cmd), .data(data),
      .ack(ack), .busy(busy), .dout(dout), .nack(nack), .scl_o(scl_o), .sda_o(sda_o), .sda_i(sda));
  assign scl = (scl_o === 1'b0) ? 1'b0 : 1'bz;
  assign sda = (sda_o === 1'b0) ? 1'b0 : 1'bz;
  mpu6050 #(.T_DO(30.0)) mpu(.scl(scl), .sda(sda));

  // the same module at its default speed, for one START
  reg  start2 = 0;
  wire busy2;
  i2c_master dut2(.clk(clk), .reset(reset), .start(start2), .cmd(START), .data(8'h00), .ack(1'b0),
      .busy(busy2), .dout(), .nack(), .scl_o(), .sda_o(), .sda_i(1'b1));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask

  // run one command and record the two lines in the middle of each quarter (first 4)
  integer cycles;
  reg [3:0] scl_q, sda_q;                      // {q0, q1, q2, q3}
  task run(input [1:0] c, input [7:0] d, input a);
    begin
      @(negedge clk); start = 1; cmd = c; data = d; ack = a;
      @(negedge clk); start = 0; cmd = ~c; data = 8'h00; ack = ~a;   // only the start cycle counts
      cycles = 0; scl_q = 4'bx; sda_q = 4'bx;
      while (busy === 1'b1 && cycles < 5000) begin
        if (cycles < 4*Q && cycles % Q == 3) begin
          scl_q = {scl_q[2:0], scl}; sda_q = {sda_q[2:0], sda};
        end
        @(negedge clk); cycles = cycles + 1;
      end
      repeat (3) @(negedge clk);
    end
  endtask

  // SCL inside WRITE and READ: 9 pulses, 4 quarters apart
  integer  pulses = 0;
  realtime t_rise = 0;
  integer  bad_period = 0;
  always @(posedge scl) begin
    if (pulses > 0 && $realtime - t_rise != 4*Q*20) bad_period = bad_period + 1;
    pulses = pulses + 1; t_rise = $realtime;
  end

  integer part, n0, n1, k, wrong;
  reg [7:0] got [0:13];
  reg [111:0] want = 112'h0100_FF00_4000_F0B0_0010_FFF0_0000;
  initial begin
    if (!$value$plusargs("part=%d", part)) part = 3;
    $display("");
    $display("---- part 1: START and STOP");
    repeat (3) @(negedge clk);
    check(scl_o === 1 && sda_o === 1 && busy === 0, "reset: SCL and SDA let go, busy = 0");
    reset = 0; repeat (10) @(negedge clk);
    check(scl_o === 1 && sda_o === 1 && busy === 0, "no start: nothing happens");

    run(START, 0, 0);
    check(cycles == 4*Q, $sformatf("START: busy for 4 quarters = %0d cycles (got %0d)", 4*Q, cycles));
    check(scl_q === 4'b0110, $sformatf("START: SCL in quarters 0..3 = 0110 (got %b)", scl_q));
    check(sda_q === 4'b1100, $sformatf("START: SDA in quarters 0..3 = 1100 (got %b)", sda_q));
    check(mpu.n_start == 1 && mpu.n_stop == 0, $sformatf("START: the device saw 1 START (%0d) and 0 STOPs (%0d)", mpu.n_start, mpu.n_stop));
    repeat (40) @(negedge clk);
    check(scl_o === 0 && sda_o === 0, "after START: both lines stay low");

    run(STOP, 0, 0);
    check(cycles == 4*Q, $sformatf("STOP: busy for 4 quarters = %0d cycles (got %0d)", 4*Q, cycles));
    check(scl_q === 4'b0111, $sformatf("STOP: SCL in quarters 0..3 = 0111 (got %b)", scl_q));
    check(sda_q === 4'b0011, $sformatf("STOP: SDA in quarters 0..3 = 0011 (got %b)", sda_q));
    check(mpu.n_start == 1 && mpu.n_stop == 1, $sformatf("STOP: the device saw 1 STOP (%0d)", mpu.n_stop));
    repeat (40) @(negedge clk);
    check(scl_o === 1 && sda_o === 1, "after STOP: both lines stay let go");

    @(negedge clk); start = 1; cmd = START; @(negedge clk); start = 0;
    repeat (6) @(negedge clk); start = 1; cmd = STOP; @(negedge clk); start = 0;
    k = 0; while (busy === 1'b1 && k < 5000) begin @(negedge clk); k = k + 1; end
    repeat (5*Q) @(negedge clk);
    check(mpu.n_start == 2 && mpu.n_stop == 1 && busy === 0 && scl_o === 0, "start while busy is ignored");
    run(STOP, 0, 0);

    @(negedge clk); start2 = 1; @(negedge clk); start2 = 0;
    k = 0; while (busy2 === 1'b1 && k < 5000) begin @(negedge clk); k = k + 1; end
    check(k == 500, $sformatf("default QUARTER = 125: START takes 500 cycles (got %0d)", k));

    if (part >= 2) begin
      $display("---- part 2: WRITE and the ACK");
      run(START, 0, 0);
      pulses = 0; bad_period = 0;
      run(WRITE, 8'hD0, 0);
      check(cycles == 36*Q, $sformatf("WRITE: busy for 9 bits = 36 quarters = %0d cycles (got %0d)", 36*Q, cycles));
      check(pulses == 9 && bad_period == 0, $sformatf("WRITE: 9 SCL pulses (%0d), evenly spaced (%0d wrong)", pulses, bad_period));
      check(mpu.sh === 8'hD0, $sformatf("WRITE D0: the device received D0, MSB first (got %h)", mpu.sh));
      check(nack === 0, "WRITE D0 (address 0x68 + write): the MPU6050 answered, nack = 0");
      check(scl_o === 0, "after WRITE: SCL stays low");
      run(WRITE, 8'h6B, 0); check(nack === 0, "WRITE 6B (register PWR_MGMT_1): nack = 0");
      run(WRITE, 8'h25, 0);
      check(nack === 0 && mpu.regs[7'h6B] === 8'h25, $sformatf("WRITE 25: register 6B = 25 (got %h)", mpu.regs[7'h6B]));
      n0 = mpu.n_stop; run(STOP, 0, 0);
      check(mpu.n_stop == n0 + 1, "STOP after a WRITE");
      run(START, 0, 0); run(WRITE, 8'hA0, 0);
      check(nack === 1, "WRITE A0 (address 0x50, nobody there): nack = 1");
      run(STOP, 0, 0);
      run(START, 0, 0); run(WRITE, 8'hD0, 0);
      check(nack === 0, "and the next good address: nack = 0 again");
      run(WRITE, 8'h6B, 0); run(WRITE, 8'h00, 0);
      n0 = mpu.n_start; run(START, 0, 0);
      check(mpu.n_start == n0 + 1, "START again without a STOP (repeated START)");
      run(STOP, 0, 0);
      check(mpu.regs[7'h6B] === 8'h00, "register 6B = 00: the MPU6050 is awake");
    end

    if (part >= 3) begin
      $display("---- part 3: READ");
      run(START, 0, 0); run(WRITE, 8'hD0, 0); run(WRITE, 8'h75, 0);
      run(START, 0, 0); run(WRITE, 8'hD1, 0);
      check(nack === 0, "WRITE D1 (address 0x68 + read): nack = 0");
      pulses = 0; bad_period = 0;
      run(READ, 8'h00, 0);
      check(cycles == 36*Q && pulses == 9 && bad_period == 0, $sformatf("READ: 36 quarters (%0d cycles), 9 SCL pulses (%0d)", cycles, pulses));
      check(dout === 8'h68, $sformatf("READ: WHO_AM_I = 68 (got %h)", dout));
      check(mpu.master_ack === 0, "READ with ack = 0: SDA let go on the 9th pulse (NACK)");
      run(STOP, 0, 0);

      run(START, 0, 0); run(WRITE, 8'hD0, 0); run(WRITE, 8'h3B, 0);
      run(START, 0, 0); run(WRITE, 8'hD1, 0);
      wrong = 0; n1 = 0;
      for (k = 0; k < 14; k = k + 1) begin
        run(READ, 8'h00, k != 13); got[k] = dout;
        if (got[k] !== want[8*(13-k) +: 8]) wrong = wrong + 1;
        if (mpu.master_ack !== (k != 13)) n1 = n1 + 1;
      end
      n0 = mpu.n_stop; run(STOP, 0, 0);
      check(n1 == 0, $sformatf("14 READs: ACK after the first 13, NACK after the last (%0d wrong)", n1));
      check(wrong == 0, $sformatf("14 READs from 3B: %h%h %h%h %h%h %h%h %h%h %h%h %h%h (%0d wrong)",
            got[0],got[1],got[2],got[3],got[4],got[5],got[6],got[7],got[8],got[9],got[10],got[11],got[12],got[13], wrong));
      check(mpu.n_stop == n0 + 1, "STOP after the last byte");
    end

    if (part >= 2) begin
      $display("---- the whole time");
      check(mpu.n_fight == 0, $sformatf("SDA never pulled low while the device sent a 1 (%0d times)", mpu.n_fight));
      check(mpu.n_timing == 0 && mpu.n_bad_stop == 0, $sformatf("SDA stable before SCL rises (%0d errors), no STOP inside a byte (%0d)", mpu.n_timing, mpu.n_bad_stop));
      run(START, 0, 0);
      @(negedge clk); start = 1; cmd = WRITE; data = 8'h00; @(negedge clk); start = 0;
      repeat (50) @(negedge clk);
      reset = 1; repeat (2) @(negedge clk);
      check(busy === 0 && scl_o === 1 && sda_o === 1, "reset inside a byte: busy = 0, both lines let go");
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks, parts 1..%0d)", pass, part);
    else           $display("%0d of %0d checks FAILED", fail, pass + fail);
    $finish;
  end

  initial begin #5_000_000; $display("FAIL  timeout"); $finish; end
endmodule
