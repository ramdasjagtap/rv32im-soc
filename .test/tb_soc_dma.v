// tb_soc_dma.v - DMA inside your soc (step 6d-3)
//
// Runs .test/dma/dma_soc.S on code/soc.v. DMA sits at 0x1000_9000, and is source 5 of the
// interrupt controller. The testbench
//   - listens on uart_tx and collects the bytes
//   - plays an SPI device: byte n is 0x30 + 0x1D * n
//   - looks into the program memory: stores made while DMA was busy must be there
// io_rdata is 0xDEADBEEF: a load that wrongly reads the io port returns it.
//
// Run:  make test-soc-dma
`timescale 1ns/1ps

module tb_soc_dma;
  localparam CPB = 16;
  reg         clk = 0, reset = 1;
  wire        io_we, tx, sclk, mosi, cs_n;
  wire [31:0] io_addr, io_wdata;
  always #10 clk = ~clk;

  reg  [7:0] sh = 8'h30, nxt = 8'h30;
  integer    n_bit = 0, n_mosi_bad = 0, n_spi = 0;
  wire       miso = sh[7];

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
      .io_wdata(io_wdata), .io_rdata(32'hDEAD_BEEF), .uart_tx(tx), .uart_rx(1'b1),
      .gpio_in(32'h0), .gpio_out(), .gpio_dir(),
      .spi_sclk(sclk), .spi_mosi(mosi), .spi_cs_n(cs_n), .spi_miso(miso),
      .i2c_scl_o(), .i2c_sda_o(), .i2c_sda_i(1'b1), .pwm_out(), .pwm_en(),
      .adc_eoc(1'b0), .adc_channel(5'd0), .adc_den(), .adc_daddr(), .adc_drdy(1'b0), .adc_dout(16'h0));

  // the SPI device, mode 0
  always @(posedge sclk) if (!reset && mosi !== 1'b1) n_mosi_bad = n_mosi_bad + 1;
  always @(negedge sclk) if (!reset) begin
    n_bit = n_bit + 1;
    if (n_bit == 8) begin n_bit = 0; n_spi = n_spi + 1; nxt = nxt + 8'h1D; sh = nxt; end
    else sh = {sh[6:0], 1'b0};
  end

  // the terminal
  reg [7:0] got [0:255], b;
  integer   n_got = 0, k;
  initial begin
    wait (!reset);
    forever begin
      @(negedge tx); repeat (CPB + CPB / 2) @(posedge clk);
      for (k = 0; k < 8; k = k + 1) begin b[k] = tx; repeat (CPB) @(posedge clk); end
      if (n_got < 256) got[n_got] = b;
      n_got = n_got + 1;
    end
  end

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, i, wrong;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
  end
  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp soc_dma.vvp +hex=dma_soc.hex   (make test-soc-dma does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (400000) @(posedge clk); disable run; end
    join
    repeat (CPB * 12) @(posedge clk);

    wrong = 0;
    for (i = 0; i < 40; i = i + 1) if (got[i] !== 48 + i) wrong = wrong + 1;
    if (n_got == 40 && wrong == 0) ok("the UART sent all 40 bytes, in order");
    else begin
      bad($sformatf("the UART sent %0d bytes (want 40), %0d of the 40 wrong or missing", n_got, wrong));
      if (n_got == 0) $display("      (uart: .we(bus_we)? ready[1]? bus_addr and bus_wdata from the DMA when gnt = 1?)");
    end
    case (exit_code)
      -1: bad("the program never wrote EXIT: see .test/out/dma_soc.dis");
      0:  ok($sformatf("dma_soc.S: all 7 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: STATUS must be 0, and RAM, DEV, COUNT must read back (is_dma? dma_rdata in dev_rdata?)");
      2:  bad("test 2: DONE never came, or a RAM store or load of the CPU went wrong while DMA used the bus (is_ram must come from ALUResult: Q94)");
      3:  bad("test 3: a GPIO, PWM or RAM value was wrong while DMA worked, or DONE never came (cpu_dev with MemRead AND MemWrite? the CPU goes first? ready[2]?)");
      4:  bad("test 4: the 100 bytes from the SPI are not all right in RAM (port B connected? bus_rdata = dev_rdata, not dev_q?)");
      5:  bad("test 5: exactly one interrupt with CLAIM = 5 (dma_irq at bit 5 of src in intc?)");
      6:  bad("test 6: COUNT = 0 must do nothing");
      8'h71: bad("test 7: DMA cannot write to the GPIO (.we(bus_we)?)");
      8'h72: bad("test 7: DMA cannot write to the I2C (.we(bus_we)?)");
      8'h73: bad("test 7: DMA cannot write to the SPI (.we(bus_we)?)");
      8'h74: bad("test 7: DMA cannot write to the timer (.we(bus_we)?)");
      8'h75: bad("test 7: DMA cannot write to the interrupt controller (.we(bus_we)?)");
      8'h76: bad("test 7: DMA cannot write to the PWM (.we(bus_we)?)");
      8'h77: bad("test 7: DMA cannot write to the ADC block (.we(bus_we)?)");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (exit_code == 0 || exit_code >= 4) begin
      if (n_spi == 100 && n_mosi_bad == 0) ok("the SPI made 100 transfers, and each one sent 0xFF");
      else bad($sformatf("the SPI made %0d transfers (want 100), %0d bits of 0xFF were wrong", n_spi, n_mosi_bad));
      wrong = 0;
      for (i = 0; i < 40; i = i + 1) if (u_soc.imem_u.instr_ram[(32'h8000 >> 2) + i] !== i + 1) wrong = wrong + 1;
      if (wrong == 0) ok("the CPU's stores to the program memory arrived too, while DMA used the bus");
      else bad("a store to the program memory was lost while DMA used the bus (is_imem must come from ALUResult: Q94)");
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
