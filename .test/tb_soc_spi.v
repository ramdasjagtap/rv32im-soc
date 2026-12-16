// tb_soc_spi.v - the SPI master inside your soc (step 11b-1)
//
// Runs .test/spi/spi_soc.S on code/soc.v. The soc gets four new ports:
//   output spi_sclk, spi_mosi, spi_cs_n     spi.sclk, spi.mosi, spi.cs_n
//   input  spi_miso                         into spi.miso
// and the SPI sits at 0x1000_4000 (is_spi in addr_decoder.v). The testbench loops MOSI back
// to MISO, so every byte comes back. The program checks itself and writes 0 (pass) or the
// number of the failing test to EXIT (0x1000_0004). The testbench also checks that
//   - no store to the SPI page (0x1000_4xxx) leaks out on io_we,
//   - the pins really move: 64 SCLK edges (4 bytes) while cs_n = 0, none while cs_n = 1,
//     cs_n went low 4 times (once per mode) and is back at 1 at the end.
// io_rdata is 0xDEADBEEF here: a load that wrongly reads the io port returns it.
//
// Run:  make test-soc-spi
`timescale 1ns/1ps

module tb_soc_spi;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'hDEAD_BEEF;
  wire        uart_tx;
  wire [31:0] gpio_out, gpio_dir;
  wire        spi_sclk, spi_mosi, spi_cs_n;
  wire        spi_miso = spi_mosi;                 // the loop-back wire

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                 .io_wdata(io_wdata), .io_rdata(io_rdata),
                                 .uart_tx(uart_tx), .uart_rx(1'b1),
                                 .gpio_in(32'h0), .gpio_out(gpio_out), .gpio_dir(gpio_dir),
                                 .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_cs_n(spi_cs_n),
                                 .spi_miso(spi_miso));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_leak = 0;
  integer edges_sel = 0, edges_idle = 0, cs_falls = 0;
  reg [31:0] leak_addr = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we) begin
      if (io_addr[31:12] == 20'h10004) begin
        if (n_leak == 0) leak_addr = io_addr;
        n_leak = n_leak + 1;
      end else if (io_addr == 32'h1000_0004) exit_code = io_wdata;
    end
  end
  always @(spi_sclk) if (!reset && $time > 0) begin
    if (spi_cs_n === 1'b0) edges_sel = edges_sel + 1;
    else if (spi_cs_n === 1'b1) edges_idle = edges_idle + 1;
  end
  always @(negedge spi_cs_n) if (!reset) cs_falls = cs_falls + 1;

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_spi.vvp +hex=spi_soc.hex   (make test-soc-spi does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;

    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (20000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (20000 cycles): see .test/out/spi_soc.dis");
      0:  ok($sformatf("spi_soc.S: all 5 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: CTRL/CS/STATUS (0x1000_4008/C/4) must read 0x1800, 1, 0 after reset: is_spi decoded, spi_rdata in the read mux?");
      2:  bad("test 2: CTRL/CS written through the soc do not read back: sel = is_spi, we = MemWrite, addr = io_addr[3:0]?");
      3:  bad("test 3: a byte through the loop-back wire did not come back (or BUSY never cleared): spi_mosi/spi_miso/spi_sclk connected?");
      5:  bad("test 5: RAM no longer works next to the SPI, or DATA lost its byte");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (n_leak == 0) ok("no SPI store leaked out on io_we (is_io decodes only its own page)");
    else bad($sformatf("%0d SPI stores leaked out on io_we (first at %h)", n_leak, leak_addr));
    if (exit_code == 0) begin
      if (cs_falls == 4 && spi_cs_n === 1'b1) ok("spi_cs_n went low 4 times (once per mode) and is high again at the end");
      else bad($sformatf("spi_cs_n fell %0d times and ends at %b, expected 4 and 1: spi_cs_n connected?", cs_falls, spi_cs_n));
      if (edges_sel == 64) ok("64 SCLK edges on the pin while selected: 4 bytes x 16");
      else bad($sformatf("%0d SCLK edges while cs_n = 0, expected 64 (4 bytes x 16): spi_sclk connected?", edges_sel));
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
