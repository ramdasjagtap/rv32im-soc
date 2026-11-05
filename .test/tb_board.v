// tb_board.v - the board build in simulation: fpga/fpga_top.v with the SAME hex files
// that `make fpga` gives Vivado (through the TEXT_HEX / DATA_HEX parameters, not loaded
// by the testbench), the 125 MHz clock, and a PC terminal on uart_tx at 115200 baud.
// If this prints the right text, the bitstream holds a working program.
//
//   make fpga-sim PROG=fib       (sets the parameters with iverilog -P)
//
// It stops when led[2] (done) turns on, or after +ms=N milliseconds (default 50).
`timescale 1ns/1ps

module tb_board #(parameter TEXT_HEX = "", DATA_HEX = "");
  localparam real BIT_NS = 1.0e9 / 115200.0;
  reg  sysclk = 0, btn0 = 0;
  wire [3:0] led;
  wire uart_tx;
  reg  uart_rx = 1;
  reg  mmcm_locked = 0;                          // driven by the MMCM stand-in
  always #4 sysclk = ~sysclk;

  fpga_top #(.TEXT_HEX(TEXT_HEX), .DATA_HEX(DATA_HEX)) dut(
      .sysclk(sysclk), .btn0(btn0), .led(led), .uart_tx(uart_tx), .uart_rx(uart_rx));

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

  integer ms;
  initial begin
    if (!$value$plusargs("ms=%d", ms)) ms = 50;
    fork : run
      begin wait (led[2] === 1'b1); #(BIT_NS * 12); disable run; end
      begin #(ms * 1_000_000.0); disable run; end
    join
    $display("");
    if (led[2] === 1'b1)
      $display("BOARD: done (LD2 on) at %0.3f ms, %0d characters at 115200 baud, LD3 (exit code bit 0) = %b",
               $realtime / 1.0e6, n_chars, led[3]);
    else
      $display("BOARD: no EXIT within %0d ms (LD2 off), %0d characters so far", ms, n_chars);
    if (bad_frames) $display("BOARD: %0d broken frames on uart_tx", bad_frames);
    $finish;
  end
endmodule
