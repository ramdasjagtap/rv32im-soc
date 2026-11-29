// tb_soc_irq.v - the timer interrupt in your soc (step 9d-3)
//
// Runs .test/timer/irq.S on code/soc.v. The program checks itself and writes
// 0 (pass) or the number of the failing test to EXIT (0x1000_0004) on the io_* port.
// The timer's irq line must reach your CPU inside soc.v; the soc's ports do not change.
//
// Run:  make test-irq
`timescale 1ns/1ps

module tb_soc_irq;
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
      $display("usage: vvp tb_soc_irq.vvp +hex=irq.hex   (make test-irq does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;

    fork : run
      begin wait (exit_code != -1); disable run; end
      begin repeat (100000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (100000 cycles): see .test/out/irq.dis");
      0:  ok($sformatf("irq.S: all 11 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: mie (0x304) must read 0 after reset, and MTIE (bit 7) must be writable");
      2:  bad("test 2: mip (0x344) bit 7 must show the timer's irq line (and no interrupt while MIE = 0)");
      3:  bad("test 3: an interrupt was taken although it was masked (MIE = 0 or mie.MTIE = 0)");
      4:  bad("test 4: the first interrupt: taken at once, mcause 0x80000007, MPIE = 1 / MIE = 0 in the handler, mepc = the next instruction");
      5:  bad("test 5: after mret, MIE must be 1 again (and the handler must have cleared mip.MTIP)");
      6:  bad("test 6: the sweep: an interrupt on some instruction or bubble of block1 broke the result or was lost/taken twice (x14 = a4 = the alarm offset k)");
      7:  bad("test 7: the divide sweep: an interrupt during a divide broke it (is the interrupt held off while a divide is in EX?)");
      8:  bad("test 8: the kernel gave a different result with interrupts");
      9:  bad("test 9: the kernel's ecalls were not counted exactly once");
      10: bad("test 10: not every alarm was taken exactly once (interrupts lost or taken twice)");
      11: bad("test 11: an interrupt after the timer was disarmed");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
