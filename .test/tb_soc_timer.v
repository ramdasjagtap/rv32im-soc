// tb_soc_timer.v - the timer inside your soc (step 9d-2)
//
// Runs .test/timer/timer_soc.S on code/soc.v. The program checks itself and writes
// 0 (pass) or the number of the failing test to EXIT (0x1000_0004) on the io_* port.
// The testbench also checks that
//   - no store to the timer page (0x1000_2xxx) leaks out on io_we (is_io excludes it),
//   - loads from the timer do not return io_rdata: io_rdata is 0xDEADBEEF here.
//
// Run:  make test-soc-timer
`timescale 1ns/1ps

module tb_soc_timer;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'hDEAD_BEEF;          // what a wrong read mux would return
  wire        uart_tx;

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(16)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                 .io_wdata(io_wdata), .io_rdata(io_rdata),
                                 .uart_tx(uart_tx), .uart_rx(1'b1));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_leak = 0;
  reg [31:0] leak_addr = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we) begin
      if (io_addr[31:12] == 20'h10002) begin
        if (n_leak == 0) leak_addr = io_addr;
        n_leak = n_leak + 1;
      end else if (io_addr == 32'h1000_0004) exit_code = io_wdata;
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_timer.vvp +hex=timer_soc.hex   (make test-soc-timer does this)");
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
      -1: bad("the program never wrote EXIT (5000 cycles): see .test/out/timer_soc.dis");
      0:  ok($sformatf("timer_soc.S: all 6 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: two back-to-back loads of mtime (0x1000_2000) must differ by 1");
      2:  bad("test 2: a load of mtime returned 0 or a large number: does the soc's read mux select the timer?");
      3:  bad("test 3: mtime high half (0x1000_2004) must be 0");
      4:  bad("test 4: mtimecmp (0x1000_2008/C) must read all ones after reset");
      5:  bad("test 5: mtimecmp written through the soc does not read back");
      6:  bad("test 6: RAM no longer works next to the timer");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase
    if (n_leak == 0) ok("no timer store leaked out on io_we (is_io excludes the timer page)");
    else bad($sformatf("%0d timer stores leaked out on io_we (first at %h): take the timer page out of is_io",
                       n_leak, leak_addr));

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
