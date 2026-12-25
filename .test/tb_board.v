// tb_board.v - the board build in simulation: fpga/fpga_top.v with the SAME hex files
// that `make fpga` gives Vivado (through the TEXT_HEX / DATA_HEX parameters, not loaded
// by the testbench), the 125 MHz clock, and a PC terminal on uart_tx at 115200 baud.
// If this prints the right text, the bitstream holds a working program.
//
//   make fpga-sim PROG=fib       (sets the parameters with iverilog -P)
//
// It stops when led[2] (done) turns on, or after +ms=N milliseconds (default 50, 500 with +packet).
//
// With +packet=FILE (one byte per line, from boot/packet.py) the FPGA holds the BOOTLOADER
// and this testbench is load.py: it sends the packet on uart_rx at 115200 baud after the
// MMCM has locked, then shows what comes back ('K', then the program's output).
//   make boot-sim PROG=fib
//
// With +keys=TEXT a person types TEXT on uart_rx, one key per millisecond (step 9e).
//
// The GPIO pins (step 10a): BTN1..BTN3, SW0..SW1, and the RGB LEDs LD4 and LD5.
//   +sw=V                the switches from the start: V = 0..3 (bit 0 = SW0, bit 1 = SW1)
//   +sw_at=T +sw_to=V    flip the switches to V at T ms
//   +press=N             press button N (1..3) at 2 ms and hold it for 1 ms
//   +press_at=T          ... at T ms instead
//   +hold=H              ... and hold it for H ms instead
//   +bounce              the button chatters like a real one: on the press and on the release
//                        it flips 0-1-0-1... 10 times within 0.75 ms before it settles
//                        (fixed pattern, the same in every run)
// Every colour change of LD4 and LD5 is listed at the end.
//
// The SPI pins (step 11b) on Pmod JB go to a W25Q64 flash model (.test/sim_models/w25q64.v).
//   +no_mpu              the MPU6050 on the I2C pins (step 12c) is not plugged in
//   +light               print how long each colour of LD4 was on in every ms (PWM, step 14a)
//   +ax=N               the sensor is tilted: raw x acceleration N (16384 = 1 g)
//   +ax_at=T +ax_to=M    ... and turned to M at T ms
//   +a0=N               the analog input A0 (step 16a): N = 0..4095 for 0..3.3 V (default 0)
//   +a0_at=T +a0_to=M    ... and turned to M at T ms
//   +a0_noise=K          the samples jump between N + K and N - K, as a noisy input does
//   +temp=N              the raw chip temperature (default 2472 = 31.00 degrees C)
//   +spi_loop            a loop-back wire instead: MISO = MOSI (JB pin 2 to pin 3)
// If the program used the SPI, a summary of the flash commands is printed at the end.
//   make fpga-sim PROG=rgb ARGS="+sw=1 +sw_at=3 +sw_to=2 +press=2 +ms=6"
`timescale 1ns/1ps

module tb_board #(parameter TEXT_HEX = "", DATA_HEX = "");
  localparam real BIT_NS = 1.0e9 / 115200.0;
  reg  sysclk = 0, btn0 = 0;
  wire [3:0] led;
  wire uart_tx;
  reg  uart_rx = 1;
  reg  mmcm_locked = 0;                          // driven by the MMCM stand-in
  reg  [3:1] btn = 0;                            // BTN1..BTN3, 1 = pressed
  reg  [1:0] sw = 0;                             // SW0, SW1,   1 = on
  wire [2:0] led4, led5;                         // RGB LEDs: [0] red, [1] green, [2] blue
  wire spi_sclk, spi_mosi, spi_cs_n, spi_miso, flash_do;   // Pmod JB (step 11b)
  wire pwm_pin;                                  // PWM channel 3, Pmod JB pin 8 (step 14a)
  tri1 i2c_scl, i2c_sda;                         // Pmod JB, with the GY-521's pull-ups (step 12c)
  always #4 sysclk = ~sysclk;

  fpga_top #(.TEXT_HEX(TEXT_HEX), .DATA_HEX(DATA_HEX)) dut(
      .sysclk(sysclk), .btn0(btn0), .led(led), .uart_tx(uart_tx), .uart_rx(uart_rx),
      .btn(btn), .sw(sw), .led4(led4), .led5(led5),
      .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_cs_n(spi_cs_n), .spi_miso(spi_miso),
      .i2c_scl(i2c_scl), .i2c_sda(i2c_sda), .pwm_pin(pwm_pin),
      .ain_p(6'b000001), .ain_n(6'b0));

  // ---------------- the MPU6050 on Pmod JB (step 12c) ----------------
  // +no_mpu: not plugged in (its SCL never moves, so it never answers)
  reg no_mpu = 0;
  initial no_mpu = $test$plusargs("no_mpu") ? 1'b1 : 1'b0;
  mpu6050 mpu(.scl(i2c_scl | no_mpu), .sda(i2c_sda));

  integer ax0, ax_at, ax_to;
  initial begin
    #1 if ($value$plusargs("ax=%d", ax0)) begin mpu.sample[0] = ax0[15:8]; mpu.sample[1] = ax0[7:0]; end
    if ($value$plusargs("ax_at=%d", ax_at) && $value$plusargs("ax_to=%d", ax_to)) begin
      #(ax_at * 1_000_000.0); mpu.sample[0] = ax_to[15:8]; mpu.sample[1] = ax_to[7:0];
    end
  end

  // ---------------- the analog input A0 (step 16a) ----------------
  integer a0 = 0, a0_at, a0_to, a0_noise = 0, temp;
  integer a0_n = 0;
  always @(posedge dut.xadc.EOC) if (dut.xadc.CHANNEL == 17) begin
    a0_n = a0_n + 1;                                    // for the NEXT sample of A0
    dut.xadc.level[17] = a0 + ((a0_n % 2) ? a0_noise : -a0_noise);
  end
  initial begin
    #1 if ($value$plusargs("temp=%d", temp)) dut.xadc.level[0] = temp;
    if (!$value$plusargs("a0_noise=%d", a0_noise)) a0_noise = 0;
    if (!$value$plusargs("a0=%d", a0)) a0 = 0;
    dut.xadc.level[17] = a0;
    if ($value$plusargs("a0_at=%d", a0_at) && $value$plusargs("a0_to=%d", a0_to)) begin
      #(a0_at * 1_000_000.0); a0 = a0_to;
    end
  end

  // ---------------- the SPI flash on Pmod JB (step 11b) ----------------
  w25q64 flash(.cs_n(spi_cs_n), .clk(spi_sclk), .di(spi_mosi), .dout(flash_do));
  assign spi_miso = $test$plusargs("spi_loop") ? spi_mosi : flash_do;
  integer spi_edges = 0;
  always @(spi_sclk) if (spi_cs_n === 1'b0) spi_edges = spi_edges + 1;

  // ---------------- buttons and switches (step 10a) ----------------
  integer sw0, sw_at, sw_to, press, press_at, hold;
  initial begin
    if ($value$plusargs("sw=%d", sw0)) sw = sw0;
    if ($value$plusargs("sw_at=%d", sw_at) && $value$plusargs("sw_to=%d", sw_to)) begin
      #(sw_at * 1_000_000.0); sw = sw_to;
    end
  end
  // contact bounce: the pin flips 10 times before it settles at `level` (gaps 40..150 us)
  task chatter(input integer n, input level);
    integer j;
    real gap [0:9];
    begin
      gap[0] = 60; gap[1] = 40; gap[2] = 110; gap[3] = 50; gap[4] = 150;
      gap[5] = 70; gap[6] = 90; gap[7] = 45;  gap[8] = 130; gap[9] = 55;
      for (j = 0; j < 10; j = j + 1) begin
        btn[n] = (j % 2 == 0) ? level : ~level;
        #(gap[j] * 1000.0);
      end
    end
  endtask
  initial begin
    if ($value$plusargs("press=%d", press)) begin
      if (!$value$plusargs("press_at=%d", press_at)) press_at = 2;
      if (!$value$plusargs("hold=%d", hold)) hold = 1;
      #(press_at * 1_000_000.0);
      if ($test$plusargs("bounce")) chatter(press, 1'b1);
      btn[press] = 1;
      #(hold * 1_000_000.0);
      if ($test$plusargs("bounce")) chatter(press, 1'b0);
      btn[press] = 0;
    end
  end

  // ---------------- the RGB LEDs: every change, listed at the end ----------------
  function [8*7-1:0] colour(input [2:0] c);    // {blue, green, red}
    case (c)
      3'd0: colour = "off";     3'd1: colour = "red";     3'd2: colour = "green";  3'd3: colour = "yellow";
      3'd4: colour = "blue";    3'd5: colour = "magenta"; 3'd6: colour = "cyan";   3'd7: colour = "white";
      default: colour = "?";
    endcase
  endfunction
  integer n_rgb = 0, kr;
  realtime rgb_t [0:63];
  reg [2:0] rgb_4 [0:63], rgb_5 [0:63];
  always @(led4 or led5) if (mmcm_locked === 1'b1 && n_rgb < 64) begin
    rgb_t[n_rgb] = $realtime; rgb_4[n_rgb] = led4; rgb_5[n_rgb] = led5; n_rgb = n_rgb + 1;
  end

  // +light: the time each colour is on, per millisecond, shown at the end
  integer n_light = 0, kc;
  realtime on_t [0:2], since [0:2];
  real light [0:3*256-1];
  reg [2:0] led4_d = 0;
  always @(led4) for (kc = 0; kc < 3; kc = kc + 1) begin
    if (led4[kc] === 1'b1 && led4_d[kc] !== 1'b1) since[kc] = $realtime;
    if (led4[kc] !== 1'b1 && led4_d[kc] === 1'b1) on_t[kc] = on_t[kc] + $realtime - since[kc];
    led4_d[kc] = led4[kc];
  end
  integer kl;
  initial if ($test$plusargs("light")) begin
    for (kl = 0; kl < 3; kl = kl + 1) begin on_t[kl] = 0; since[kl] = 0; end
    while (n_light < 256) begin
      #(1_000_000.0);
      for (kl = 0; kl < 3; kl = kl + 1) begin
        if (led4[kl] === 1'b1) begin on_t[kl] = on_t[kl] + $realtime - since[kl]; since[kl] = $realtime; end
        light[3*n_light + kl] = on_t[kl] / 1.0e4; on_t[kl] = 0;
      end
      n_light = n_light + 1;
    end
  end

  integer n_chars = 0, bad_frames = 0;
  always begin : terminal
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    #(BIT_NS / 2);
    if (uart_tx !== 1'b0) bad_frames = bad_frames + 1;
    else begin
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);
      if (uart_tx !== 1'b1) bad_frames = bad_frames + 1;
      $write("%c", d);
      n_chars = n_chars + 1;
    end
  end

  // ---------------- load.py: send a packet on uart_rx ----------------
  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask
  reg [7:0] pkt [0:8191];
  reg [8*512-1:0] pkt_file;
  integer n_pkt, k;
  initial begin
    if ($value$plusargs("packet=%s", pkt_file)) begin
      for (k = 0; k < 8192; k = k + 1) pkt[k] = 8'hxx;
      $readmemh(pkt_file, pkt);
      n_pkt = 0; while (n_pkt < 8192 && pkt[n_pkt] !== 8'hxx) n_pkt = n_pkt + 1;
      wait (mmcm_locked === 1'b1);
      #(BIT_NS * 4);
      $display("load.py: sending %0d bytes (%0d instruction words) at 115200 baud", n_pkt,
               {pkt[4], pkt[3], pkt[2], pkt[1]});
      for (k = 0; k < n_pkt; k = k + 1) pc_send(pkt[k]);
    end
  end

  // ---------------- a person at the keyboard: +keys=TEXT ----------------
  // Types TEXT on uart_rx, one key every millisecond, starting 1 ms after the MMCM locks
  // (step 9e: the UART receive interrupt). Example:
  //   make fpga-sim PROG=demo ARGS="+keys=hello +ms=20"
  reg [8*256-1:0] keys;
  integer nk, ik;
  initial begin
    if ($value$plusargs("keys=%s", keys)) begin
      nk = 0; while (nk < 256 && keys[8*nk +: 8] != 8'h00) nk = nk + 1;
      wait (mmcm_locked === 1'b1);
      for (ik = nk - 1; ik >= 0; ik = ik - 1) begin
        #(1_000_000.0);
        pc_send(keys[8*ik +: 8]);
      end
    end
  end

  // LD3: with the LEDS register (0x1000_000C, step 9d-4) software drives it. The changes
  // are counted and timed here and shown at the end, so they do not cut into the UART text.
  integer led3_changes = 0;
  realtime led3_first = 0, led3_last = 0;
  reg led3_prev = 1'bx;
  always @(led[3]) begin
    if (led3_prev !== 1'bx && led[3] !== 1'bx) begin      // not the first value after reset
      led3_changes = led3_changes + 1;
      if (led3_changes == 1) led3_first = $realtime;
      led3_last = $realtime;
    end
    led3_prev = led[3];
  end

  integer ms;
  initial begin
    if (!$value$plusargs("ms=%d", ms)) ms = $test$plusargs("packet") ? 500 : 50;   // sending takes time too
    fork : run
      begin wait (led[2] === 1'b1); #(BIT_NS * 12); disable run; end
      begin #(ms * 1_000_000.0); disable run; end
    join
    $display("");
    if (led[2] === 1'b1)
      $display("BOARD: done (LD2 on) at %0.3f ms, %0d characters at 115200 baud, LD3 = %b",
               $realtime / 1.0e6, n_chars, led[3]);
    else
      $display("BOARD: no EXIT within %0d ms (LD2 off), %0d characters so far", ms, n_chars);
    if (led3_changes > 1)
      $display("BOARD: LD3 changed %0d times, first at %0.3f ms, every %0.3f ms on average",
               led3_changes, led3_first / 1.0e6, (led3_last - led3_first) / (led3_changes - 1) / 1.0e6);
    else if (led3_changes == 1)
      $display("BOARD: LD3 changed once, at %0.3f ms", led3_first / 1.0e6);
    if (bad_frames) $display("BOARD: %0d broken frames on uart_tx", bad_frames);
    if (mpu.n_start > 0 && !no_mpu)
      $display("BOARD: MPU6050: %0d STARTs, %0d STOPs, %0d bytes read, %0d registers written, %0d I2C errors",
               mpu.n_start, mpu.n_stop, mpu.n_rd, mpu.n_wr, mpu.n_fight + mpu.n_timing + mpu.n_bad_stop);
    if (flash.n_cmd > 0 || spi_edges > 0)
      $display("BOARD: SPI flash: %0d commands, %0d page programs, %0d erases, %0d ignored (no WEL or busy), %0d cut in a byte, %0d MOSI timing errors, %0d SCLK edges",
               flash.n_cmd, flash.n_prog, flash.n_erase, flash.n_ignored, flash.n_partial, flash.n_timing, spi_edges);
    if (flash.n_prog > 0 || flash.n_erase > 0)
      $display("BOARD: SPI flash: last page program at %06h, last sector erase at %06h", flash.last_prog, flash.last_erase);
    for (kr = 0; kr < n_rgb; kr = kr + 1)
      $display("BOARD: %8.3f ms  LD4 %0s, LD5 %0s", rgb_t[kr] / 1.0e6, colour(rgb_4[kr]), colour(rgb_5[kr]));
    if ($test$plusargs("light")) begin
      for (kr = 0; kr < n_light; kr = kr + 1)
        $display("LIGHT: %3d ms  red %5.1f %%  green %5.1f %%  blue %5.1f %%", kr + 1, light[3*kr], light[3*kr+1], light[3*kr+2]);
      // the wiring of channel 3: only it is on, once 1 and once 0
      force dut.u_soc.pwm_en = 4'b1000; force dut.u_soc.pwm_out = 4'b1000; #1000;
      if (pwm_pin === 1'b1 && led4 === dut.drive[10:8]) begin
        force dut.u_soc.pwm_out = 4'b0000; #1000;
        if (pwm_pin === 1'b0) $display("LIGHT: channel 3 reaches pwm_pin and not LD4");
        else $display("LIGHT: pwm_pin must be 0 when pwm_out[3] = 0 (got %b)", pwm_pin);
      end else $display("LIGHT: with only pwm_out[3] = 1: pwm_pin = %b (want 1), LD4 = %b (want the GPIO's %b)", pwm_pin, led4, dut.drive[10:8]);
    end
    $finish;
  end
endmodule
