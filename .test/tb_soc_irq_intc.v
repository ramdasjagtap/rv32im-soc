// tb_soc_irq_intc.v - the interrupt controller in your soc (step 13b-2)
//
// Runs .test/irq/irq_intc.S on code/soc.v. In soc.v the four request wires go into intc.v,
// src[1] UART, src[2] GPIO, src[3] SPI, src[4] I2C, and its irq drives irq_ext. The block sits
// at 0x1000_6000 (is_intc in addr_decoder.v).
// The testbench wires MISO to MOSI, adds the I2C pull-ups and the MPU6050 model, and acts on
// the command letters of the program. EXIT: 0 = pass, n = test n failed.
//
// Run:  make test-irq-intc
`timescale 1ns/1ps

module tb_soc_irq_intc;
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 20.0;
  reg         clk = 0, reset = 1, uart_rx = 1;
  reg  [31:0] pins = 0;
  wire        io_we, mosi, i2c_scl_o, i2c_sda_o;
  wire [31:0] io_addr, io_wdata;
  tri1        scl, sda;                            // the pull-up resistors

  always #10 clk = ~clk;                           // 50 MHz

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
      .io_wdata(io_wdata), .io_rdata(32'h0), .uart_tx(), .uart_rx(uart_rx),
      .gpio_in(pins), .gpio_out(), .gpio_dir(),
      .spi_sclk(), .spi_mosi(mosi), .spi_cs_n(), .spi_miso(mosi),
      .i2c_scl_o(i2c_scl_o), .i2c_sda_o(i2c_sda_o), .i2c_sda_i(sda));
  assign scl = (i2c_scl_o === 1'b0) ? 1'b0 : 1'bz;
  assign sda = (i2c_sda_o === 1'b0) ? 1'b0 : 1'bz;
  mpu6050 mpu(.scl(scl), .sda(sda));

  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
    if (io_we && io_addr == 32'h1000_0000)
      case (io_wdata[7:0])
        "P": pins[0] = 1'b1;
        "R": pins = 0;
        "S": fork pc_send("x"); join_none
        default: ;
      endcase
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp soc_irq_intc.vvp +hex=irq_intc.hex   (make test-irq-intc does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (400000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (400000 cycles): see .test/out/irq_intc.dis");
      0:  ok($sformatf("irq_intc.S: all 6 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: after reset ENABLE must read 6 and PENDING, CLAIM 0 (is_intc in the decoder? intc_rdata in ReadData?)");
      2:  bad("test 2: an SPI byte with SPI not enabled: PENDING = 8, CLAIM = 0, no mip.MEIP (spi_irq on src[3]? irq_ext only from the controller?)");
      3:  bad("test 3: ENABLE = 1E must raise mip.MEIP with CLAIM = 3, and clearing the SPI must drop both (intc.irq -> irq_ext?)");
      4:  bad("test 4: the end of an I2C START must give CLAIM = 4 (i2c_irq on src[4]?)");
      5:  bad("test 5: all four ask: CLAIM must say 1 UART, 2 GPIO, 3 SPI, 4 I2C, then 0");
      6:  bad("test 6: by interrupt: one trap must serve 1, 2, 3, 4 in this order, once each");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (mpu.n_fight == 0 && mpu.n_bad_stop == 0) ok("no I2C errors seen by the MPU6050");
    else bad("I2C errors seen by the MPU6050");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
