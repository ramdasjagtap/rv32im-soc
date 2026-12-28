// tb_riscv_tests.v - run one program of the official riscv-tests on code/soc.v
//
//   vvp sim.vvp +text=prog.text.hex +data=prog.data.hex     (see run_riscv_tests.sh)
//
// The program stores its result to "tohost" (0x1000_0000, the I/O port of the soc):
// 1 = every check passed, 2n+1 = check number n failed.
`timescale 1ns/1ps

module tb_riscv_tests;
  localparam WORDS = 16384, MAX_CLOCKS = 60000;
  reg clk = 0, reset = 1;
  always #10 clk = ~clk;

  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  soc #(.CLKS_PER_BIT(16), .TEXT_HEX("rv32i_test.hex")) u_soc (
      .clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr), .io_wdata(io_wdata), .io_rdata(32'h0),
      .uart_rx(1'b1), .gpio_in(32'h0), .spi_miso(1'b1), .i2c_sda_i(1'b1),
      .adc_eoc(1'b0), .adc_channel(5'h0), .adc_drdy(1'b0), .adc_dout(16'h0));

  reg [1023:0] text_file, data_file;
  reg [31:0]   data [0:WORDS-1];
  integer      i, clocks = 0;

  initial begin
    if (!$value$plusargs("text=%s", text_file) || !$value$plusargs("data=%s", data_file)) begin
      $display("FAIL usage: +text=FILE +data=FILE"); $finish;
    end
    #1;   // after the $readmemh of imem.v at time 0
    for (i = 0; i < WORDS; i = i + 1) begin u_soc.imem_u.instr_ram[i] = 32'h0; data[i] = 32'h0; end
    $readmemh(text_file, u_soc.imem_u.instr_ram);
    $readmemh(data_file, data);
    for (i = 0; i < WORDS; i = i + 1)
      {u_soc.dmem_u.lane3.ram[i], u_soc.dmem_u.lane2.ram[i],
       u_soc.dmem_u.lane1.ram[i], u_soc.dmem_u.lane0.ram[i]} = data[i];
    repeat (2) @(negedge clk);
    reset = 0;
  end

  always @(posedge clk) if (!reset) begin
    clocks = clocks + 1;
    if (io_we && io_addr == 32'h1000_0000) begin
      if (io_wdata === 32'd1) $display("PASS %0d clocks", clocks);
      else                    $display("FAIL check %0d (tohost = %0d)", io_wdata >> 1, io_wdata);
      $finish;
    end
    if (clocks == MAX_CLOCKS) begin
      $display("FAIL no result after %0d clocks, PC = %h", clocks, u_soc.PC); $finish;
    end
  end
endmodule
