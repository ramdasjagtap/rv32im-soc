// tb_soc_irq_uart.v - the UART receive interrupt in your soc (step 9e)
//
// Runs .test/uart/irq_uart.S on code/soc.v with CLKS_PER_BIT = 16. The testbench is the PC:
// each time the program writes 'S' to CONSOLE (0x1000_0000) it sends the next letter of
// "abcdefghijklmno" on uart_rx, and it decodes uart_tx. The program's handler echoes the
// letters b..o in upper case ('a' is read by polling, without an interrupt).
// The program reports through EXIT: 0 = pass, n = test n failed.
//
// Run:  make test-irq-uart
`timescale 1ns/1ps

module tb_soc_irq_uart;
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 10.0;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'h0;
  wire        uart_tx;
  reg         uart_rx = 1;

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                  .io_wdata(io_wdata), .io_rdata(io_rdata),
                                  .uart_tx(uart_tx), .uart_rx(uart_rx));

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1, n_req = 0, n_sent = 0;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
    if (io_we && io_addr == 32'h1000_0000 && io_wdata[7:0] == "S") n_req = n_req + 1;
  end

  // the PC: send one letter per request
  reg [8*15-1:0] letters = "abcdefghijklmno";
  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask
  always begin
    wait (n_req > n_sent && n_sent < 15);
    pc_send(letters[8*(14 - n_sent) +: 8]);
    n_sent = n_sent + 1;
  end

  // the PC: receive the echo
  reg [7:0] got [0:63];
  integer   n_got = 0, bad_frames = 0;
  always begin : pc_rx
    integer b;
    reg [7:0] d;
    @(negedge uart_tx);
    if (!reset) begin
      #(BIT_NS / 2);
      if (uart_tx !== 1'b0) bad_frames = bad_frames + 1;
      for (b = 0; b < 8; b = b + 1) begin #(BIT_NS); d[b] = uart_tx; end
      #(BIT_NS);
      if (uart_tx !== 1'b1) bad_frames = bad_frames + 1;
      got[n_got % 64] = d;
      n_got = n_got + 1;
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  string echo;
  integer k;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_irq_uart.vvp +hex=irq_uart.hex   (make test-irq-uart does this)");
      $finish;
    end
    #1 $readmemh(hexfile, u_soc.imem_u.instr_ram);
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 0;

    fork : run
      begin wait (exit_code != -1); repeat (CPB * 12) @(posedge clk); disable run; end
      begin repeat (400000) @(posedge clk); disable run; end
    join

    case (exit_code)
      -1: bad("the program never wrote EXIT (400000 cycles): see .test/out/irq_uart.dis");
      0:  ok($sformatf("irq_uart.S: all 5 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: mie.MEIE (bit 11) must be writable");
      2:  bad("test 2: mip.MEIP (bit 11) must show the UART's rx_valid, with no interrupt while MIE = 0");
      3:  bad("test 3: a received byte must cause an interrupt with mcause 0x8000000B (and the handler must run)");
      4:  bad("test 4: with the UART and the timer pending together, the UART (mcause 0x8000000B) must go first");
      5:  bad("test 5: UART and timer interrupts mixed: main's result changed, or a byte or alarm was lost or taken twice");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase

    echo = "";
    for (k = 0; k < n_got && k < 64; k = k + 1) echo = {echo, string'(got[k])};
    if (echo == "BCDEFGHIJKLMNO") ok("the PC received the echo \"BCDEFGHIJKLMNO\" (b..o through the interrupt)");
    else if (exit_code == 0 || n_got > 0) bad($sformatf("the PC received \"%0s\", expected \"BCDEFGHIJKLMNO\"", echo));
    else bad("the PC received no echo");
    if (bad_frames) bad($sformatf("%0d broken frames on uart_tx", bad_frames));

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
