// tb_soc_irq_gpio.v - the GPIO and the UART share irq_ext in your soc (step 10b-2)
//
// Runs .test/gpio/irq_gpio.S on code/soc.v with CLKS_PER_BIT = 16. In soc.v the two
// interrupt outputs are ORed onto the CPU's one external interrupt:
//   irq_ext = (UART irq) | (GPIO irq)
// The testbench is the outside world: each command letter the program writes to CONSOLE
// (0x1000_0000) presses or releases GPIO pins or sends a byte on uart_rx (see irq_gpio.S).
// The program reports through EXIT: 0 = pass, n = test n failed.
//
// Run:  make test-irq-gpio
`timescale 1ns/1ps

module tb_soc_irq_gpio;
  localparam integer CPB = 16;
  localparam real    BIT_NS = CPB * 10.0;
  reg         clk = 0, reset = 1;
  wire        io_we;
  wire [31:0] io_addr, io_wdata;
  wire [31:0] io_rdata = 32'h0;
  wire        uart_tx;
  reg         uart_rx = 1;
  reg  [31:0] pins = 0;
  wire [31:0] gpio_out, gpio_dir;

  always #5 clk = ~clk;

  soc #(.CLKS_PER_BIT(CPB)) u_soc(.clk(clk), .reset(reset), .io_we(io_we), .io_addr(io_addr),
                                  .io_wdata(io_wdata), .io_rdata(io_rdata),
                                  .uart_tx(uart_tx), .uart_rx(uart_rx),
                                  .gpio_in(pins), .gpio_out(gpio_out), .gpio_dir(gpio_dir));

  task pc_send(input [7:0] d);
    integer b;
    begin
      uart_rx = 0; #(BIT_NS);
      for (b = 0; b < 8; b = b + 1) begin uart_rx = d[b]; #(BIT_NS); end
      uart_rx = 1; #(BIT_NS);
    end
  endtask

  integer pass = 0, fail = 0, cycles = 0, exit_code = -1;
  reg [7:0] cmd;
  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (io_we && io_addr == 32'h1000_0004) exit_code = io_wdata;
    if (io_we && io_addr == 32'h1000_0000) begin
      cmd = io_wdata[7:0];
      case (cmd)
        "P": pins[0] = 1'b1;
        "Q": pins[2] = 1'b1;
        "R": pins = 0;
        "S": fork pc_send("x"); join_none
        "B": begin
               // the last data bit of the byte and the press land together
               fork begin #(BIT_NS * 8.5); pins[0] = 1'b1; end pc_send("x"); join_none
             end
        default: ;
      endcase
    end
  end

  task ok(input string what);  begin pass = pass + 1; $display("PASS  %0s", what); end endtask
  task bad(input string what); begin fail = fail + 1; $display("FAIL  %0s", what); end endtask

  reg [8*256-1:0] hexfile;
  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("usage: vvp tb_soc_irq_gpio.vvp +hex=irq_gpio.hex   (make test-irq-gpio does this)");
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
      -1: bad("the program never wrote EXIT (400000 cycles): see .test/out/irq_gpio.dis");
      0:  ok($sformatf("irq_gpio.S: all 7 tests passed in the soc (%0d cycles)", cycles));
      1:  bad("test 1: a press on a pin with IRQ_EN = 0 must not raise mip.MEIP or IRQ_PEND");
      2:  bad("test 2: with IRQ_EN = 1 a press must raise mip.MEIP (irq_ext = UART irq | GPIO irq), and W1C must drop it");
      3:  bad("test 3: one press must give exactly ONE interrupt with mcause 0x8000000B, though the pin stays held");
      4:  bad("test 4: release + press again must give a second interrupt (and the release none)");
      5:  bad("test 5: a UART byte on the shared line: the handler must find the UART, with no GPIO interrupt");
      6:  bad("test 6: a press and a byte together: both must be served exactly once");
      7:  bad("test 7: a press on pin 2 must show IRQ_PEND bit 2, and no interrupt may come without a pending device");
      default: bad($sformatf("the program reported %0d", exit_code));
    endcase

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
