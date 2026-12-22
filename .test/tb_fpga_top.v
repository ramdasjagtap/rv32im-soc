// tb_fpga_top.v - test for fpga/fpga_top.v (step 8d-2: the PYNQ-Z2 top level)
//
//   module fpga_top #(parameter HEARTBEAT_BIT = 25) (
//       input  sysclk,          // 125 MHz from the board
//       input  btn0,            // reset button, 1 = pressed
//       output [3:0] led,       // led[0] heartbeat, led[1] running (out of reset),
//                               // led[2] done (the program stored to EXIT), led[3] your choice
//       output uart_tx,         // to the CP2102's RXD
//       input  uart_rx);        // from the CP2102's TXD
//   with the soc instance named u_soc:  soc #(.CLKS_PER_BIT(...)) u_soc (...);
//
// MMCME2_BASE and BUFG come from .test/sim_models/xilinx_prims.v (simulation stand-ins).
// The program is .test/uart/hi.S: it prints "Hi\n", echoes 3 letters in uppercase, then
// stores to EXIT. The "PC" here talks at a real 115200 baud, so CLKS_PER_BIT must be right
// for the 50 MHz clock.
//
// Checks: the MMCM makes 50 MHz; reset is held while LOCKED = 0; reset is released on a
// clock edge (synchronised), not when the button happens to let go; "Hi\n" and the echo
// work at 115200 baud; the LEDs; the reset button restarts the program.
//
// Run:  make test-fpga-top             (builds hi.S, then runs this)
//       make wave-fpga-top             also write tb_fpga_top.vcd and open GTKWave
`timescale 1ns/1ps

module tb_fpga_top;
  localparam real BIT_NS = 1.0e9 / 115200.0;     // 8680.6 ns: the PC's baud rate

  reg  sysclk = 0, btn0 = 0;
  wire [3:0] led;
  wire uart_tx;
  reg  uart_rx = 1;

  always #4 sysclk = ~sysclk;                    // 125 MHz

  fpga_top #(.HEARTBEAT_BIT(4)) dut(.sysclk(sysclk), .btn0(btn0), .led(led),
                                    .uart_tx(uart_tx), .uart_rx(uart_rx),
                                    .btn(3'b000), .sw(2'b00), .led4(), .led5(),    // GPIO pins, step 10a
                                    .spi_sclk(), .spi_mosi(), .spi_cs_n(), .spi_miso(1'b1),   // SPI, step 11b
                                    .i2c_scl(), .i2c_sda());   // I2C, step 12c

  reg mmcm_locked = 0;                           // driven by the MMCM stand-in
  wire clk   = dut.u_soc.clk;
  wire reset = dut.u_soc.reset;

  integer pass = 0, fail = 0;
  task ok(input [8*90-1:0] what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input [8*90-1:0] what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  // ---------------- the PC terminal on uart_tx (115200 baud) ----------------
  reg [7:0] got [0:63];
  integer n_got = 0, bad_frames = 0;
  always begin : pc_rx
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    #(BIT_NS / 2);
    if (uart_tx !== 1'b0) bad_frames = bad_frames + 1;
    else begin
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);
      if (uart_tx !== 1'b1) bad_frames = bad_frames + 1;
      got[n_got % 64] = d;
      n_got = n_got + 1;
    end
  end
  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask
  function [8*16-1:0] shown(input integer first, input integer n);
    integer k;
    begin
      shown = "";
      for (k = 0; k < n && first + k < n_got; k = k + 1)
        shown = {shown, (got[(first + k) % 64] == 8'h0a) ? "\\n" :
                        (got[(first + k) % 64] < 8'h20 || got[(first + k) % 64] > 8'h7e) ? "?" :
                        {got[(first + k) % 64]}};
    end
  endfunction

  // ---------------- watchers ----------------
  integer reset_while_unlocked = 0, cycles_unlocked = 0;
  always @(posedge clk) if (!mmcm_locked) begin
    cycles_unlocked = cycles_unlocked + 1;
    if (reset === 1'b0) reset_while_unlocked = reset_while_unlocked + 1;   // x at time 0 is fine
  end
  realtime last_clk_edge = 0;
  realtime release_offset = -1;
  integer releases = 0;
  always @(posedge clk) last_clk_edge = $realtime;
  always @(negedge reset) begin
    release_offset = $realtime - last_clk_edge;
    releases = releases + 1;
  end
  integer hb_toggles = 0;
  always @(led[0]) if (!reset) hb_toggles = hb_toggles + 1;

  // wait until at least n bytes arrived, or `limit` ns passed (a plain wait() on $realtime
  // never wakes up, so the time limit runs in parallel)
  task wait_got(input integer n, input real limit);
    fork : w
      begin wait (n_got >= n); disable w; end
      begin #(limit); disable w; end
    join
  endtask
  task wait_release(input integer n, input real limit);
    fork : wr
      begin wait (releases > n); disable wr; end
      begin #(limit); disable wr; end
    join
  endtask

  // ---------------- run ----------------
  realtime t0, t1, period, t_press;
  integer i, n0, delay_cycles;
  reg [8*256-1:0] hexfile;

  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_fpga_top.vvp +hex=hi.hex   (make test-fpga-top does this)");
      $finish;
    end
    if ($test$plusargs("vcd")) begin
      $dumpfile("tb_fpga_top.vcd"); $dumpvars(0, tb_fpga_top);
      $display("writing tb_fpga_top.vcd (open it with: gtkwave tb_fpga_top.vcd)");
    end
    #1 $readmemh(hexfile, dut.u_soc.imem_u.instr_ram);

    // ---- 1. the clock ----
    wait (mmcm_locked === 1'b1);
    @(posedge clk); t0 = $realtime;
    repeat (10) @(posedge clk); t1 = $realtime;
    period = (t1 - t0) / 10.0;
    if (period > 19.99 && period < 20.01) ok("the MMCM makes a 50 MHz clock (20 ns) from the 125 MHz sysclk");
    else begin
      bad("the soc clock must be 50 MHz");
      $display("      measured period %0.3f ns = %0.2f MHz; see the MMCM line above", period, 1000.0 / period);
    end

    // ---- 2. reset while the MMCM is not locked ----
    if (cycles_unlocked == 0)
      $display("NOTE  no clock edges before LOCKED, so check 2 could not see anything");
    if (reset_while_unlocked == 0) ok("the soc stays in reset while the MMCM is not locked");
    else begin
      bad("reset must be 1 while LOCKED = 0 (the clock is not stable yet)");
      $display("      reset was 0 on %0d of %0d clock edges before LOCKED", reset_while_unlocked, cycles_unlocked);
    end

    // ---- 3. the program runs at 115200 baud ----
    wait_got(3, 1_000_000);
    if (n_got >= 3 && got[0] === "H" && got[1] === "i" && got[2] === 8'h0a && bad_frames == 0)
      ok("the PC received \"Hi\\n\" at 115200 baud");
    else begin
      bad("the PC should receive \"Hi\\n\" at 115200 baud");
      $display("      received %0d bytes: \"%0s\", broken frames: %0d", n_got, shown(0, 3), bad_frames);
      if (n_got == 0) $display("      nothing on uart_tx: is u_soc out of reset (led[1] = %b)? is uart_tx connected?", led[1]);
      else $display("      wrong bytes or broken frames usually mean CLKS_PER_BIT does not match 50 MHz / 115200");
    end
    if (led[1] === 1'b1) ok("led[1] = 1: the soc is running (out of reset)");
    else bad("led[1] must be 1 while the soc is out of reset");

    // the echo: the PC types "abc"
    for (i = 0; i < 3; i = i + 1) begin
      n0 = n_got;
      pc_send("a" + i);
      wait_got(n0 + 1, 400_000);
    end
    #(BIT_NS * 12);
    if (n_got >= 6 && got[3] === "A" && got[4] === "B" && got[5] === "C")
      ok("the PC typed \"abc\" on uart_rx and got \"ABC\" back");
    else begin
      bad("\"abc\" sent on uart_rx should come back as \"ABC\"");
      $display("      received after \"Hi\\n\": \"%0s\"; is uart_rx connected to the soc?", shown(3, 3));
    end
    #(BIT_NS * 2);
    if (led[2] === 1'b1) ok("led[2] = 1: the program stored to EXIT (done)");
    else bad("led[2] must turn on when the program stores to EXIT (io_we at 0x1000_0004)");
    if (hb_toggles >= 10) ok("led[0] blinks (heartbeat from a counter on the 50 MHz clock)");
    else bad("led[0] must toggle: a counter bit HEARTBEAT_BIT on the soc clock");

    // ---- 4. press the button: reset now, release on a clock edge ----
    @(posedge clk); #7;                          // in the middle of a clock period
    btn0 = 1; t_press = $realtime;
    #1;
    begin : wait_reset
      delay_cycles = 0;
      while (reset !== 1'b1 && delay_cycles < 10) begin @(posedge clk); #1; delay_cycles = delay_cycles + 1; end
    end
    if (reset === 1'b1 && delay_cycles == 0) ok("pressing btn0 puts the soc into reset at once");
    else if (reset === 1'b1) ok("pressing btn0 puts the soc into reset (after a few clock edges)");
    else bad("pressing btn0 must put the soc into reset");
    repeat (5) @(posedge clk);
    if (led[2] === 1'b0 && led[1] === 1'b0) ok("during reset led[1] (running) and led[2] (done) are 0");
    else bad("reset must clear led[2] (done), and led[1] must show 0 while in reset");
    @(posedge clk); #13;                         // let go 13 ns after an edge: between two edges
    n0 = releases;
    btn0 = 0;
    wait_release(n0, 10_000);
    if (releases > n0 && release_offset < 0.01)
      ok("reset is released right on a clock edge (synchronised)");
    else if (releases > n0) begin
      bad("reset must be released on a clock edge, through flip-flops");
      $display("      reset dropped %0.1f ns after a clock edge, when the button let go", release_offset);
    end else bad("reset never dropped after btn0 was released");

    // ---- 5. after the reset the program runs again ----
    n0 = n_got;
    wait_got(n0 + 3, 1_000_000);
    if (n_got >= n0 + 3 && got[n0 % 64] === "H" && got[(n0 + 1) % 64] === "i")
      ok("after the button the program starts again: \"Hi\\n\"");
    else begin
      bad("after a reset with btn0 the program should print \"Hi\\n\" again");
      $display("      received: \"%0s\"", shown(n0, 3));
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end

  initial begin
    #(8_000_000);
    $display("FAIL  timeout: is the MMCM locked (mmcm_locked = %b), the soc out of reset (reset = %b)?",
             mmcm_locked, reset);
    $finish;
  end
endmodule
