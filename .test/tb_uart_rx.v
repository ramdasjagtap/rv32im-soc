// tb_uart_rx.v - unit test for code/uart_rx.v (step 8b: the 8N1 receiver)
//
//   module uart_rx #(parameter CLKS_PER_BIT = 868)
//                  (input clk, reset, input rx,
//                   output reg [7:0] data, output reg valid);
//
//   valid is 1 for exactly ONE clock cycle when a byte has arrived; data holds the
//   byte from then on, unchanged until the next valid (the CPU may read it much later). A frame whose stop bit is 0 is not a
//   byte (framing error): no valid for it.
//
// The test drives the rx line itself, with its own timing in nanoseconds, so it can
// send a little too fast or too slow, the way a real PC's clock differs from yours:
//   * all 256 byte values, back to back, at the exact baud rate
//   * the same 3 % too fast and 3 % too slow (sampling in the middle of each bit
//     tolerates that; sampling at the edges does not)
//   * a short glitch on the idle line (2 cycles of 0): must not start a byte
//   * a frame with a bad stop bit: no valid, and the next byte must still arrive
//   * reset in the middle of a byte
//   * loopback: YOUR uart_tx.v sends 64 bytes, uart_rx.v must receive them
// CLKS_PER_BIT = 16 here so that it runs fast; the design must work for any value.
//
// Run:  make test-uart-rx                      PASS / FAIL with what was sent and received
//       make test-uart-rx ARGS=+verbose        every byte
//       make wave-uart-rx                      also write tb_uart_rx.vcd and open GTKWave
//
// Timing: the clock period is 10 ns, so one bit is 160 ns at the exact rate.
`timescale 1ns/1ps

module tb_uart_rx;
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 10.0;

  reg        clk = 0, reset = 1;
  reg        line = 1;                    // the rx line, driven by this testbench
  reg        use_tx = 0;                  // 1: the line comes from uart_tx (loopback)
  reg        tx_start = 0;
  reg  [7:0] tx_data = 0;
  wire       tx_line, tx_busy;
  wire       rx = use_tx ? tx_line : line;
  wire [7:0] data;
  wire       valid;

  always #5 clk = ~clk;

  uart_rx #(.CLKS_PER_BIT(CPB)) dut(.clk(clk), .reset(reset), .rx(rx), .data(data), .valid(valid));
  uart_tx #(.CLKS_PER_BIT(CPB)) txu(.clk(clk), .reset(reset), .start(tx_start), .data(tx_data),
                                    .tx(tx_line), .busy(tx_busy));

  integer pass = 0, fail = 0, verbose = 0, shown = 0;

  // ---------------- watch valid: count pulses, remember what arrived ----------------
  integer n_valid = 0, last_len = 0, run = 0, long_valid = 0;
  reg [7:0] got [0:511];
  // data must hold the received byte until the next valid (the CPU reads it later)
  reg [7:0] held = 0;
  integer data_moved = 0, moved_at = -1;
  reg [7:0] moved_from = 0, moved_to = 0;
  always @(posedge clk) begin
    #1;
    if (!reset && n_valid > 0 && valid !== 1'b1 && data !== held) begin
      if (data_moved == 0) begin moved_from = held; moved_to = data; moved_at = $time; end
      data_moved = data_moved + 1;
      held = data;
    end
    if (valid === 1'b1) held = data;
    if (valid === 1'b1) begin
      if (run == 0) begin
        got[n_valid % 512] = data;
        n_valid = n_valid + 1;
      end
      run = run + 1;
      if (run == 2) long_valid = long_valid + 1;
    end else run = 0;
  end

  // ---------------- drive one frame on the line ----------------
  task send_frame(input [7:0] d, input real bit_ns, input stop_bit);
    integer b;
    begin
      line = 0;                     #(bit_ns);          // start bit
      for (b = 0; b < 8; b = b + 1) begin
        line = d[b];                #(bit_ns);          // d0 first
      end
      line = stop_bit;              #(bit_ns);          // stop bit
      line = 1;
    end
  endtask

  // send bytes and check that exactly these arrived, in order
  reg [7:0] sent [0:511];
  task check_received(input integer first, input integer count, input [8*44-1:0] what);
    integer i, bad;
    begin
      bad = 0;
      if (n_valid - first != count) begin
        bad = 1;
        $display("FAIL  %0s: sent %0d bytes, valid came %0d times", what, count, n_valid - first);
      end
      for (i = 0; i < count && i < n_valid - first; i = i + 1)
        if (got[(first + i) % 512] !== sent[i]) begin
          if (!bad || shown < 8) begin
            $display("FAIL  %0s: byte %0d sent 0x%h = %b, received 0x%h = %b", what, i, sent[i], sent[i],
                     got[(first + i) % 512], got[(first + i) % 512]);
            if (got[(first + i) % 512] === {sent[i][0], sent[i][1], sent[i][2], sent[i][3],
                                            sent[i][4], sent[i][5], sent[i][6], sent[i][7]})
              $display("      the bits are mirrored: d0 is the FIRST bit on the line (LSB first)");
            else if (got[(first + i) % 512] === (sent[i] >> 1) || got[(first + i) % 512] === (sent[i] << 1))
              $display("      shifted by one bit: check how many bits are shifted in, and where sampling starts");
            shown = shown + 1;
          end
          bad = 1;
        end
      if (bad) fail = fail + 1;
      else begin pass = pass + 1; $display("PASS  %0s", what); end
    end
  endtask

  integer i, start_n;
  real fast, slow;

  initial begin : main
    verbose = $test$plusargs("verbose");
    if ($test$plusargs("vcd")) begin
      $dumpfile("tb_uart_rx.vcd");
      $dumpvars(0, tb_uart_rx);
      $display("writing tb_uart_rx.vcd (open it with: gtkwave tb_uart_rx.vcd)");
    end
    repeat (3) @(posedge clk); #1;
    if (valid !== 1'b0) begin fail = fail + 1; $display("FAIL  during reset valid must be 0 (valid=%b)", valid); end
    @(negedge clk); reset = 0;
    repeat (5 * CPB) @(posedge clk); #1;
    if (n_valid != 0) begin fail = fail + 1; $display("FAIL  valid came on an idle line"); end
    else begin pass = pass + 1; $display("PASS  idle line: no valid"); end

    // ---- one byte, then show it ----
    start_n = n_valid;
    sent[0] = 8'h41;
    send_frame(8'h41, BIT_NS, 1);
    repeat (CPB) @(posedge clk);
    check_received(start_n, 1, "one byte, 'A' = 0x41");
    if (fail) begin
      $display("      the line carried: start 0 | d0..d7 = 1 0 0 0 0 0 1 0 | stop 1, each bit %0d cycles", CPB);
      $display("      valid pulses seen: %0d   data now = 0x%h", n_valid - start_n, data);
    end

    // ---- all 256 values back to back ----
    start_n = n_valid;
    for (i = 0; i < 256; i = i + 1) begin sent[i] = i; send_frame(i, BIT_NS, 1); end
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 256, "all 256 byte values, back to back");

    // ---- baud rate a little off ----
    fast = BIT_NS * 0.97; slow = BIT_NS * 1.03;
    start_n = n_valid;
    for (i = 0; i < 64; i = i + 1) begin sent[i] = $random; send_frame(sent[i], fast, 1); end
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 64, "64 bytes sent 3 % too fast");
    start_n = n_valid;
    for (i = 0; i < 64; i = i + 1) begin sent[i] = $random; send_frame(sent[i], slow, 1); end
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 64, "64 bytes sent 3 % too slow");

    // ---- data must not change between two valids ----
    if (data_moved == 0) begin pass = pass + 1; $display("PASS  data holds the last byte until the next valid"); end
    else begin
      fail = fail + 1;
      $display("FAIL  data changed %0d times between valid pulses (first at %0t ns: 0x%h -> 0x%h)",
               data_moved, moved_at, moved_from, moved_to);
      $display("      data is the working register: it changes while the next byte comes in.");
      $display("      Copy the finished byte into data in the same cycle as valid, and only then.");
    end

    // ---- valid must be a single-cycle pulse ----
    if (long_valid == 0) begin pass = pass + 1; $display("PASS  valid is always exactly one cycle long"); end
    else begin fail = fail + 1; $display("FAIL  valid stayed high for more than one cycle (%0d times)", long_valid); end

    // ---- a glitch is not a start bit ----
    start_n = n_valid;
    @(negedge clk); line = 0; repeat (2) @(negedge clk); line = 1;
    repeat (12 * CPB) @(posedge clk);
    if (n_valid == start_n) begin pass = pass + 1; $display("PASS  a 2-cycle glitch on the idle line is ignored"); end
    else begin fail = fail + 1; $display("FAIL  a 2-cycle glitch started a byte (valid came, data = 0x%h)", data);
      $display("      check the start bit again in its MIDDLE before you start receiving"); end

    // ---- bad stop bit: not a byte, and the next byte still arrives ----
    start_n = n_valid;
    send_frame(8'h5A, BIT_NS, 0);
    #(BIT_NS * 3);                         // let the line be idle again
    if (n_valid == start_n) begin pass = pass + 1; $display("PASS  a frame with a 0 stop bit gives no valid"); end
    else begin fail = fail + 1; $display("FAIL  a frame with a 0 stop bit gave valid (data = 0x%h)", data); end
    start_n = n_valid;
    sent[0] = 8'hC3;
    send_frame(8'hC3, BIT_NS, 1);
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 1, "the next byte after a bad stop bit");

    // ---- reset in the middle of a byte ----
    fork
      send_frame(8'hFF, BIT_NS, 1);
      begin #(BIT_NS * 4); @(negedge clk); reset = 1; @(negedge clk); reset = 0; end
    join
    repeat (2 * CPB) @(posedge clk);
    start_n = n_valid;
    sent[0] = 8'h7E;
    send_frame(8'h7E, BIT_NS, 1);
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 1, "the first byte after a reset mid-byte");

    // ---- loopback with your uart_tx ----
    use_tx = 1;
    start_n = n_valid;
    for (i = 0; i < 64; i = i + 1) begin
      sent[i] = $random;
      @(negedge clk); tx_data = sent[i]; tx_start = 1;
      @(negedge clk); tx_start = 0;
      #1; while (tx_busy) @(negedge clk);
    end
    repeat (2 * CPB) @(posedge clk);
    check_received(start_n, 64, "loopback: uart_tx -> uart_rx, 64 bytes");
    use_tx = 0;

    if (verbose) for (i = 0; i < n_valid && i < 512; i = i + 1) $display("      byte %0d received: 0x%h", i, got[i]);
    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end

  initial begin
    #(5_000_000);
    $display("FAIL  timeout (the whole test takes about 0.75 ms of simulated time; is busy or valid stuck?)");
    $finish;
  end
endmodule
