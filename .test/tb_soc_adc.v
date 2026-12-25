// tb_soc_adc.v - the ADC block inside your soc (step 16a-2)
//
// Runs .test/adc/adc_soc.S on code/soc.v. The soc gets six new ports, the wires to the XADC:
//   input        adc_eoc        adc.eoc            output       adc_den     adc.den
//   input  [4:0] adc_channel    adc.channel        output [6:0] adc_daddr   adc.daddr
//   input        adc_drdy       adc.drdy
//   input [15:0] adc_dout       adc.dout
// The block sits at 0x1000_8000 (is_adc in addr_decoder.v). Its address input has SIX bits:
// io_addr[5:0]. Its irq is source 6 of the interrupt controller.
// io_rdata is 0xDEADBEEF here: a load that wrongly reads the io port returns it.
// The testbench plays the XADC: channel n always gives 0x100 + 0x11 * n.
//
// Run:  make test-soc-adc
`timescale 1ns/1ps

module tb_soc_adc;
  reg         clk = 0, reset = 1;
  wire        io_we, den;
  wire [31:0] io_addr, io_wdata;
  wire [6:0]  daddr;
  reg         eoc = 0, drdy = 0;
  reg  [4:0]  channel = 0;
  reg  [15:0] dout = 16'hDEAD;

  always #10 clk = ~clk;                           // 50 MHz

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
      .io_wdata(io_wdata), .io_rdata(32'hDEAD_BEEF), .uart_tx(), .uart_rx(1'b1),
      .gpio_in(32'h0), .gpio_out(), .gpio_dir(),
      .spi_sclk(), .spi_mosi(), .spi_cs_n(), .spi_miso(1'b1),
      .i2c_scl_o(), .i2c_sda_o(), .i2c_sda_i(1'b1), .pwm_out(), .pwm_en(),
      .adc_eoc(eoc), .adc_channel(channel), .adc_den(den), .adc_daddr(daddr),
      .adc_drdy(drdy), .adc_dout(dout));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_den = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (den === 1'b1) n_den = n_den + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
  end

  // ---------------- the stand-in for the XADC ----------------
  function [4:0] next_ch(input [4:0] c);
    case (c)
      0: next_ch = 17;  17: next_ch = 21;  21: next_ch = 22;  22: next_ch = 25;
      25: next_ch = 29; 29: next_ch = 31;  31: next_ch = 8;   default: next_ch = 0;
    endcase
  endfunction
  reg [6:0] asked;
  always @(negedge clk) if (den === 1'b1) begin
    asked = daddr;
    repeat (4) @(negedge clk);
    drdy = 1; dout = {12'h100 + 12'h011 * asked[4:0], 4'hB};
    @(negedge clk); drdy = 0; dout = 16'hDEAD;
  end
  initial begin
    wait (!reset); repeat (300) @(negedge clk);
    forever begin
      eoc = 1; @(negedge clk); eoc = 0;
      repeat (2) @(negedge clk);
      channel = next_ch(channel);
      repeat (50) @(negedge clk);
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp soc_adc.vvp +hex=adc_soc.hex   (make test-soc-adc does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (60000) @(posedge clk); disable run; end
    join

    if (n_den > 0) ok("adc_den and adc_daddr come out of the soc: the XADC is asked");
    else bad("adc_den never went to 1: are adc_eoc, adc_channel and adc_den connected to the adc block?");
    case (exit_code)
      -1: bad("the program never wrote EXIT (60000 cycles): see .test/out/adc_soc.dis");
      0:  ok($sformatf("adc_soc.S: all 5 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: after reset STATUS, IRQ_EN and A0 must read 0 (is_adc in the decoder? adc_rdata in dev_rdata?)");
      2:  bad("test 2: NEW must go to 1 and A0, A5, TEMP must hold their channels (adc_drdy, adc_dout, adc_daddr? addr with 6 bits, io_addr[5:0]?)");
      3:  bad("test 3: IRQ_EN must read back 1 (sel = is_adc? we = MemWrite?)");
      4:  bad("test 4: every new A0 sample must interrupt once with CLAIM = 6 (adc_irq at bit 6 of src in intc?)");
      5:  bad("test 5: the GPIO, the PWM or the RAM no longer answers: is the dev_rdata line still complete?");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
