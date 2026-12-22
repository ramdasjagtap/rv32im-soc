// mpu6050.v - a simulation model of an InvenSense MPU6050 on I2C, enough for step 12.
//
//   module mpu6050 #(ADDR = 7'h68) (input scl, inout sda);
//     scl   the master's clock (this model never stretches it)
//     sda   open-drain, like the real pin: the model only pulls it low or lets it go.
//           The testbench needs a pull-up on the wire (tri1 or pullup).
//
// The I2C protocol it understands (7-bit address, MSB first, 9 SCL pulses per byte):
//   write registers:  START  ADDR+W  reg  d0 d1 ...                     STOP
//   read registers:   START  ADDR+W  reg  START  ADDR+R  d0 d1 ... dn   STOP
//                     (the master ACKs d0..dn-1 and NACKs dn, the last one)
// The model ACKs (pulls SDA low on the 9th pulse) its own address and every byte written to
// it; any other address gets no ACK, and the model ignores the bus until the next START.
// The register pointer goes up by one after every byte read or written.
//
// Registers (the real chip has more; these are the ones step 12 uses):
//   0x75 WHO_AM_I    0x68, read-only
//   0x6B PWR_MGMT_1  0x40 after power-up: bit 6 SLEEP. Write 0x00 to wake it up.
//   0x3B..0x48       ACCEL_X, ACCEL_Y, ACCEL_Z, TEMP, GYRO_X, GYRO_Y, GYRO_Z: 16 bits each,
//                    high byte first. All 0 while asleep; awake, a board lying flat:
//                    ACCEL 0x0100 0xFF00 0x4000 (+1/64 g, -1/64 g, +1 g at +-2 g full scale)
//                    TEMP  0xF0B0 (-3920: 25.0 C = raw / 340 + 36.53)
//                    GYRO  0x0010 0xFFF0 0x0000
//   anything else    reads 0, writes are kept
//
// Timing like the real chip: SDA changes T_DO after SCL falls (default 300 ns), and SDA from
// the master must be stable 50 ns before SCL rises.
// Counters for the testbench:
//   n_start, n_stop     START / STOP conditions seen (a repeated START counts as a START)
//   n_addr_nack         address bytes for another device (not ACKed)
//   n_wr, n_rd          register bytes written / read
//   n_fight             the model let SDA go (sending a 1, or the master's ACK bit) but SDA
//                       was 0 at the rising SCL edge: the master pulled it low at the wrong time
//   n_timing            SDA changed less than 50 ns before a rising SCL edge
//   n_bad_stop          a STOP in the middle of a byte
`timescale 1ns/1ps

module mpu6050 #(parameter [6:0] ADDR = 7'h68, parameter real T_DO = 300.0) (
    input scl,
    inout sda
);
  reg drv = 1;                                // 0 = pull SDA low, 1 = let go
  assign sda = drv ? 1'bz : 1'b0;

  reg [7:0] regs [0:127];
  integer i;
  initial begin
    for (i = 0; i < 128; i = i + 1) regs[i] = 8'h00;
    regs[7'h75] = 8'h68;
    regs[7'h6B] = 8'h40;
  end
  reg [7:0] sample [0:13];
  initial begin
    sample[0]  = 8'h01; sample[1]  = 8'h00;   // ACCEL_X  +256
    sample[2]  = 8'hFF; sample[3]  = 8'h00;   // ACCEL_Y  -256
    sample[4]  = 8'h40; sample[5]  = 8'h00;   // ACCEL_Z  16384 = 1 g
    sample[6]  = 8'hF0; sample[7]  = 8'hB0;   // TEMP     -3920 = 25.0 C
    sample[8]  = 8'h00; sample[9]  = 8'h10;   // GYRO_X   +16
    sample[10] = 8'hFF; sample[11] = 8'hF0;   // GYRO_Y   -16
    sample[12] = 8'h00; sample[13] = 8'h00;   // GYRO_Z   0
  end

  function [7:0] rd(input [6:0] a);
    if (a >= 7'h3B && a <= 7'h48) rd = regs[7'h6B][6] ? 8'h00 : sample[a - 7'h3B];
    else rd = regs[a];
  endfunction

  integer n_start = 0, n_stop = 0, n_addr_nack = 0, n_wr = 0, n_rd = 0;
  integer n_fight = 0, n_timing = 0, n_bad_stop = 0;

  reg       active = 0;                       // a START was seen and the address was ours
  reg       first = 0;                        // the next byte received is the address byte
  reg       sending = 0;                      // the master reads: the model drives SDA
  reg       start_send = 0;                   // address+R was ACKed: send from the next pulse
  reg       got_ptr = 0;                      // in a write: the register number has arrived
  reg [6:0] ptr = 0;
  reg [7:0] sh, out_b;
  reg       ack_it, master_ack;
  integer   cnt = 0;                          // rising SCL edges in this byte, 0..9
  realtime  t_sda = 0;

  task drive(input v);
    begin drv <= #(T_DO) v; end
  endtask

  reg       bus = 0;                          // between START and STOP; a STOP without a START
                                              // (power-up, SDA x -> 1) does not count

  // START and STOP: SDA moves while SCL is high
  always @(negedge sda) if (scl === 1'b1) begin
    n_start = n_start + 1; bus = 1;
    active = 1; first = 1; sending = 0; start_send = 0; cnt = 0;
    drv <= 1;
  end
  always @(posedge sda) if (scl === 1'b1) begin
    if (bus) n_stop = n_stop + 1;
    bus = 0;
    if (active && cnt > 1) n_bad_stop = n_bad_stop + 1;   // 1: STOP's own SCL pulse
    active = 0; sending = 0; got_ptr = 0; cnt = 0;
    drv <= 1;
  end

  always @(sda) t_sda = $realtime;

  always @(posedge scl) if (active) begin
    if ($realtime - t_sda < 50.0) n_timing = n_timing + 1;
    if (cnt < 8) begin
      if (sending) begin
        if (out_b[7 - cnt] && sda === 1'b0) n_fight = n_fight + 1;
      end else sh = {sh[6:0], sda === 1'b1};
    end else if (cnt == 8) begin
      if (sending) master_ack = (sda === 1'b0);
    end
    cnt = cnt + 1;
  end

  always @(negedge scl) if (active) begin
    if (cnt == 8) begin                       // 8 bits are through: the 9th is the ACK bit
      if (sending) drive(1);                  // let go: the master answers ACK or NACK
      else begin
        got_byte(sh);
        drive(ack_it ? 1'b0 : 1'b1);
      end
    end else if (cnt == 9) begin              // the ACK bit is over
      cnt = 0;
      if (start_send) begin                   // after our ACK of address+R: bit 7 of d0
        start_send = 0; sending = 1;
        drive(out_b[7]);
      end else if (sending) begin
        if (master_ack) begin                 // ACK: the master wants another byte
          out_b = rd(ptr); ptr = ptr + 1; n_rd = n_rd + 1;
          drive(out_b[7]);
        end else begin                        // NACK: that was the last; wait for STOP
          sending = 0; active = 0; drive(1);
        end
      end else if (!ack_it) begin             // not our address: ignore until next START
        active = 0; drive(1);
      end else drive(1);
    end else if (sending && cnt >= 1 && cnt < 8) drive(out_b[7 - cnt]);
  end

  // a byte from the master has arrived; decide whether to ACK it
  task got_byte(input [7:0] b);
    begin
      if (first) begin
        first = 0;
        if (b[7:1] == ADDR) begin
          ack_it = 1;
          if (b[0]) begin                     // read: the first data byte goes out right
            start_send = 1;                   // after the ACK bit
            out_b = rd(ptr); ptr = ptr + 1; n_rd = n_rd + 1;
          end else got_ptr = 0;
        end else begin
          ack_it = 0; n_addr_nack = n_addr_nack + 1;
        end
      end else if (!got_ptr) begin
        ptr = b[6:0]; got_ptr = 1; ack_it = 1;
      end else begin
        if (ptr != 7'h75) regs[ptr] = b;
        ptr = ptr + 1; n_wr = n_wr + 1; ack_it = 1;
      end
    end
  endtask
endmodule
