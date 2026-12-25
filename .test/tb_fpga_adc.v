// tb_fpga_adc.v - the real XADC inside fpga/fpga_top.v, and the pins A0..A5 (step 16a-3)
//
//   fpga_top gets   input [5:0] ain_p, ain_n     A0..A5: ain_p[0] is A0
//   and an instance XADC #(...) xadc (...)       (.test/sim_models/xilinx_prims.v has a stand-in)
//
// The six pins do not sit on the XADC inputs in order: A0 = VAUX1, A1 = VAUX9, A2 = VAUX6,
// A3 = VAUX15, A4 = VAUX5, A5 = VAUX13. This test puts a voltage on ONE pin after the other
// and looks which register of adc.v changes. No program is needed: adc.v works on its own.
//
// Run:  make test-fpga-adc
`timescale 1ns/1ps

module tb_fpga_adc;
  reg        sysclk = 0, btn0 = 0, mmcm_locked = 0;
  reg  [5:0] ain_p = 0, ain_n = 0;
  always #4 sysclk = ~sysclk;                    // 125 MHz

  fpga_top dut(.sysclk(sysclk), .btn0(btn0), .led(), .uart_tx(), .uart_rx(1'b1),
               .btn(3'b000), .sw(2'b00), .led4(), .led5(),
               .spi_sclk(), .spi_mosi(), .spi_cs_n(), .spi_miso(1'b1), .i2c_scl(), .i2c_sda(), .pwm_pin(),
               .ain_p(ain_p), .ain_n(ain_n));

  integer pass = 0, fail = 0, i, k, n_eoc = 0, n_drdy = 0, wrong;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask
  always @(posedge dut.clk) begin
    if (dut.xadc.EOC === 1'b1)  n_eoc  = n_eoc + 1;
    if (dut.xadc.DRDY === 1'b1) n_drdy = n_drdy + 1;
  end
  task round; repeat (2000) @(posedge dut.clk); endtask      // more than two whole sequences

  reg [4:0] vaux [0:5];
  initial begin
    vaux[0] = 1; vaux[1] = 9; vaux[2] = 6; vaux[3] = 15; vaux[4] = 5; vaux[5] = 13;
    wait (mmcm_locked); wait (dut.reset === 1'b0);
    for (i = 0; i < 6; i = i + 1) dut.xadc.level[16 + vaux[i]] = 12'h300 + 12'h111 * i;
    round;
    check(n_eoc > 5, "the XADC converts (EOC): clock, reset and INIT_41 are right");
    if (n_eoc <= 5) $display("      DCLK = clk? RESET = reset? INIT_41 = 16'h2FFE?");
    check(n_drdy > 5, "adc.v asks and the XADC answers (DEN, DADDR, DRDY)");
    check(dut.u_soc.ad.result[6] === 12'h9A8, "TEMP: the chip temperature arrives in adc.v (DO, CHANNEL, INIT_48)");
    if (dut.u_soc.ad.result[6] !== 12'h9A8) $display("      TEMP = %h, expected 9a8", dut.u_soc.ad.result[6]);
    wrong = 0;
    for (k = 0; k < 6; k = k + 1) if (dut.u_soc.ad.result[k] !== 0) wrong = wrong + 1;
    check(wrong == 0, "all six pins at 0 V: A0..A5 read 0");

    for (i = 0; i < 6; i = i + 1) begin
      ain_p = 6'b1 << i; round; wrong = 0;
      for (k = 0; k < 6; k = k + 1)
        if (dut.u_soc.ad.result[k] !== ((k == i) ? 12'h300 + 12'h111 * i : 12'h0)) wrong = wrong + 1;
      check(wrong == 0, $sformatf("a voltage on pin A%0d: only register A%0d shows it", i, i));
      if (wrong != 0) begin
        $write("      A0..A5 read");
        for (k = 0; k < 6; k = k + 1) $write(" %h", dut.u_soc.ad.result[k]);
        $display(", expected %h in A%0d and 000 elsewhere (A%0d must go to VAUXP[%0d])", 12'h300 + 12'h111 * i, i, i, vaux[i]);
      end
    end

    ain_p = 6'h3F; wrong = 0;
    for (i = 0; i < 6; i = i + 1) begin
      ain_n = 6'b1 << i; round;
      for (k = 0; k < 6; k = k + 1) if ((dut.u_soc.ad.result[k] === 0) !== (k == i)) wrong = wrong + 1;
    end
    check(wrong == 0, "ain_n goes to VAUXN in the same order as ain_p to VAUXP");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
