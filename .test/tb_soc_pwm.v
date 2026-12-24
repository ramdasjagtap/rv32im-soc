// tb_soc_pwm.v - the PWM block inside your soc (step 14a-2)
//
// Runs .test/pwm/pwm_soc.S on code/soc.v. The soc gets two new ports:
//   output [3:0] pwm_out    pwm.pwm_out
//   output [3:0] pwm_en     pwm.pwm_en
// and the block sits at 0x1000_7000 (is_pwm in addr_decoder.v). Its address input has FIVE
// bits: io_addr[4:0]. The program checks the registers, switches the channels on and writes
// EXIT (0 = pass, n = test n failed). Then the testbench measures the four pins.
// io_rdata is 0xDEADBEEF here: a load that wrongly reads the io port returns it.
//
// Run:  make test-soc-pwm
`timescale 1ns/1ps

module tb_soc_pwm;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [3:0]  pwm_out, pwm_en;

  always #10 clk = ~clk;                           // 50 MHz

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
      .io_wdata(io_wdata), .io_rdata(32'hDEAD_BEEF), .uart_tx(), .uart_rx(1'b1),
      .gpio_in(32'h0), .gpio_out(), .gpio_dir(),
      .spi_sclk(), .spi_mosi(), .spi_cs_n(), .spi_miso(1'b1),
      .i2c_scl_o(), .i2c_sda_o(), .i2c_sda_i(1'b1),
      .pwm_out(pwm_out), .pwm_en(pwm_en));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, k, c;
  integer high[0:3];
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp soc_pwm.vvp +hex=pwm_soc.hex   (make test-soc-pwm does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (5000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (5000 cycles): see .test/out/pwm_soc.dis");
      0:  ok($sformatf("pwm_soc.S: all 3 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: after reset PERIOD must read 50000, ENABLE and DUTY0 0 (is_pwm in the decoder? pwm_rdata in ReadData?)");
      2:  bad("test 2: PERIOD and DUTY0..3 must read back (sel = is_pwm? we = MemWrite? addr with 5 bits, io_addr[4:0]?)");
      3:  bad("test 3: the GPIO or the RAM no longer answers: is the ReadData line still complete?");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (exit_code == 0) begin
      if (pwm_en === 4'b1111) ok("pwm_en = 1111 comes out of the soc");
      else bad($sformatf("pwm_en must be 1111 (got %b): connected to the port?", pwm_en));
      for (c = 0; c < 4; c = c + 1) high[c] = 0;
      for (k = 0; k < 3000; k = k + 1) begin
        @(negedge clk);
        for (c = 0; c < 4; c = c + 1) if (pwm_out[c] === 1'b1) high[c] = high[c] + 1;
      end
      if (high[0] == 750 && high[1] == 1500 && high[2] == 2250 && high[3] == 60)
        ok("the pins over 3 periods: high for 25 %, 50 %, 75 %, 2 % of the time");
      else bad($sformatf("the pins over 3 periods: high for %0d, %0d, %0d, %0d clocks, want 750, 1500, 2250, 60",
                         high[0], high[1], high[2], high[3]));
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
