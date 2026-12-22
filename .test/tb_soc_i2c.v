// tb_soc_i2c.v - the I2C master inside your soc (step 12c-1)
//
// Runs .test/i2c/i2c_soc.S on code/soc.v. The soc gets three new ports:
//   output i2c_scl_o, i2c_sda_o     i2c.scl_o, i2c.sda_o   (0 = pull low, 1 = let go)
//   input  i2c_sda_i                into i2c.sda_i
// and the I2C sits at 0x1000_5000 (is_i2c in addr_decoder.v). The testbench adds the open-drain
// wires, the pull-ups and the MPU6050 model. The program checks itself and writes 0 (pass) or
// the number of the failing test to EXIT (0x1000_0004).
// io_rdata is 0xDEADBEEF here: a load that wrongly reads the io port returns it.
//
// Run:  make test-soc-i2c
`timescale 1ns/1ps

module tb_soc_i2c;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire        i2c_scl_o, i2c_sda_o;
  tri1        scl, sda;                            // the pull-up resistors

  always #10 clk = ~clk;                           // 50 MHz

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
      .io_wdata(io_wdata), .io_rdata(32'hDEAD_BEEF), .uart_tx(), .uart_rx(1'b1),
      .gpio_in(32'h0), .gpio_out(), .gpio_dir(),
      .spi_sclk(), .spi_mosi(), .spi_cs_n(), .spi_miso(1'b1),
      .i2c_scl_o(i2c_scl_o), .i2c_sda_o(i2c_sda_o), .i2c_sda_i(sda));
  assign scl = (i2c_scl_o === 1'b0) ? 1'b0 : 1'bz;
  assign sda = (i2c_sda_o === 1'b0) ? 1'b0 : 1'bz;
  mpu6050 mpu(.scl(scl), .sda(sda));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_leak = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we) begin
      if (io_addr[31:12] == 20'h10005) n_leak = n_leak + 1;
      else if (io_addr == 32'h1000_0004) exit_code = io_wdata;
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp soc_i2c.vvp +hex=i2c_soc.hex   (make test-soc-i2c does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;
    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (200000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (200000 cycles): see .test/out/i2c_soc.dis");
      0:  ok($sformatf("i2c_soc.S: all 5 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: STATUS (0x1000_5004) must read 0 after reset: is_i2c decoded, i2c_rdata in the read mux?");
      2:  bad("test 2: a store to CMD (0x1000_5008) must set BUSY: sel = is_i2c, we = MemWrite, addr = io_addr[3:0]?");
      3:  bad("test 3: WHO_AM_I did not read 68 (or a NACK): i2c_scl_o, i2c_sda_o, i2c_sda_i connected?");
      4:  bad("test 4: address 0x50 (nobody there) must give NACK: i2c_sda_i connected to sda_i?");
      5:  bad("test 5: RAM no longer works next to the I2C, or STATUS changed");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (n_leak == 0) ok("no I2C store leaked out on io_we (is_io decodes only its own page)");
    else bad($sformatf("%0d I2C stores leaked out on io_we", n_leak));
    if (exit_code == 0) begin
      if (mpu.n_start == 3 && mpu.n_stop == 2 && scl === 1'b1 && sda === 1'b1) ok("on the pins: 3 STARTs, 2 STOPs, both lines let go at the end");
      else bad($sformatf("on the pins: %0d STARTs, %0d STOPs, expected 3 and 2", mpu.n_start, mpu.n_stop));
      if (mpu.n_fight == 0 && mpu.n_timing == 0 && mpu.n_bad_stop == 0) ok("no I2C errors seen by the MPU6050");
      else bad($sformatf("I2C errors: %0d fights, %0d timing, %0d bad STOPs", mpu.n_fight, mpu.n_timing, mpu.n_bad_stop));
    end
    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
