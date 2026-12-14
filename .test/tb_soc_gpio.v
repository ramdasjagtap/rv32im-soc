// tb_soc_gpio.v - the GPIO inside your soc (step 10a-3)
//
// Runs .test/gpio/gpio_soc.S on code/soc.v. The soc gets three new ports:
//   input  [31:0] gpio_in     the pins, into gpio.pin_in
//   output [31:0] gpio_out    gpio.pin_out
//   output [31:0] gpio_dir    gpio.pin_dir
// and the GPIO sits at 0x1000_3000 (is_gpio in addr_decoder.v).
// The testbench loops the pins back: gpio_in = {16'hCAFE, gpio_out[15:0]}.
// The program checks itself and writes 0 (pass) or the number of the failing test to
// EXIT (0x1000_0004) on the io_* port. The testbench also checks that
//   - no store to the GPIO page (0x1000_3xxx) leaks out on io_we (is_io = its own page),
//   - a store to LEDS (0x1000_000C) still comes out on io_we (the io page still works),
//   - gpio_out and gpio_dir hold what the program wrote.
// io_rdata is 0xDEADBEEF here: a load that wrongly reads the io port returns it.
//
// Run:  make test-soc-gpio
`timescale 1ns/1ps

module tb_soc_gpio;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'hDEAD_BEEF;          // what a wrong read mux would return
  wire        uart_tx;
  wire [31:0] gpio_out, gpio_dir;
  wire [31:0] gpio_in = {16'hCAFE, gpio_out[15:0]};

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                 .io_wdata(io_wdata), .io_rdata(io_rdata),
                                 .uart_tx(uart_tx), .uart_rx(1'b1),
                                 .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_dir(gpio_dir));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_leak = 0, n_leds = 0;
  reg [31:0] leak_addr = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we) begin
      if (io_addr[31:12] == 20'h10003) begin
        if (n_leak == 0) leak_addr = io_addr;
        n_leak = n_leak + 1;
      end else if (io_addr == 32'h1000_000C && io_wdata == 1) n_leds = n_leds + 1;
      else if (io_addr == 32'h1000_0004) exit_code = io_wdata;
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_gpio.vvp +hex=gpio_soc.hex   (make test-soc-gpio does this)");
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
      -1: bad("the program never wrote EXIT (5000 cycles): see .test/out/gpio_soc.dis");
      0:  ok($sformatf("gpio_soc.S: all 6 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: OUT/DIR (0x1000_3000/8) must read 0 after reset: is is_gpio decoded, and is the GPIO in the read mux?");
      2:  bad("test 2: OUT/DIR written through the soc do not read back: sel = is_gpio, we = MemWrite, gpio_rdata in the read mux?");
      3:  bad("test 3: IN (0x1000_3004) must read the pins {16'hCAFE, OUT[15:0]}: gpio_in -> pin_in, rdata in the mux?");
      4:  bad("test 4: a store to IN changed OUT or DIR");
      6:  bad("test 6: RAM no longer works next to the GPIO");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (n_leak == 0) ok("no GPIO store leaked out on io_we (is_io decodes only its own page)");
    else bad($sformatf("%0d GPIO stores leaked out on io_we (first at %h): is_io must be addr[31:12] == 20'h10000",
                       n_leak, leak_addr));
    if (exit_code == 0) begin                  // only meaningful when the program ran to the end
    if (n_leds == 1) ok("a store to LEDS (0x1000_000C) still reaches the io port");
    else bad($sformatf("the store to LEDS came out on io_we %0d times, expected once: is is_io still the 0x1000_0xxx page?", n_leds));
    if (gpio_out === 32'h0000_2700 && gpio_dir === 32'h0000_3F00) ok("gpio_out and gpio_dir hold what the program wrote");
    else bad($sformatf("gpio_out = %h, gpio_dir = %h, expected 00002700 and 00003f00", gpio_out, gpio_dir));
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
