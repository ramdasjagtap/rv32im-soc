// xilinx_prims.v - simple SIMULATION stand-ins for the two Xilinx primitives that
// fpga/fpga_top.v uses. Vivado has the real ones; Icarus Verilog does not.
// Only for .test/tb_fpga_top.v: never synthesise this file.
//
//   MMCME2_BASE  CLKOUT0 = CLKIN1 x CLKFBOUT_MULT_F / DIVCLK_DIVIDE / CLKOUT0_DIVIDE_F
//                LOCKED goes to 1 some time after the input clock runs (and RST = 0)
//                It checks what the real one requires: VCO 600..1200 MHz,
//                CLKFBOUT connected back to CLKFBIN.
//   BUFG         a wire
`timescale 1ns/1ps
`ifndef TB_TOP
`define TB_TOP tb_fpga_top
`endif

module MMCME2_BASE #(
    parameter BANDWIDTH = "OPTIMIZED",
    parameter real CLKFBOUT_MULT_F = 5.0,
    parameter real CLKFBOUT_PHASE = 0.0,
    parameter real CLKIN1_PERIOD = 0.0,
    parameter real CLKOUT0_DIVIDE_F = 1.0,
    parameter integer CLKOUT1_DIVIDE = 1, CLKOUT2_DIVIDE = 1, CLKOUT3_DIVIDE = 1,
    parameter integer CLKOUT4_DIVIDE = 1, CLKOUT5_DIVIDE = 1, CLKOUT6_DIVIDE = 1,
    parameter real CLKOUT0_DUTY_CYCLE = 0.5, CLKOUT1_DUTY_CYCLE = 0.5, CLKOUT2_DUTY_CYCLE = 0.5,
    parameter real CLKOUT3_DUTY_CYCLE = 0.5, CLKOUT4_DUTY_CYCLE = 0.5, CLKOUT5_DUTY_CYCLE = 0.5,
    parameter real CLKOUT6_DUTY_CYCLE = 0.5,
    parameter real CLKOUT0_PHASE = 0.0, CLKOUT1_PHASE = 0.0, CLKOUT2_PHASE = 0.0,
    parameter real CLKOUT3_PHASE = 0.0, CLKOUT4_PHASE = 0.0, CLKOUT5_PHASE = 0.0,
    parameter real CLKOUT6_PHASE = 0.0,
    parameter CLKOUT4_CASCADE = "FALSE",
    parameter integer DIVCLK_DIVIDE = 1,
    parameter real REF_JITTER1 = 0.0,
    parameter STARTUP_WAIT = "FALSE"
) (
    input  CLKIN1, CLKFBIN, RST, PWRDWN,
    output reg CLKOUT0 = 0, output CLKOUT0B, CLKOUT1, CLKOUT1B, CLKOUT2, CLKOUT2B, CLKOUT3, CLKOUT3B,
    output CLKOUT4, CLKOUT5, CLKOUT6,
    output reg CLKFBOUT = 0, output CLKFBOUTB,
    output reg LOCKED = 0
);
    assign CLKOUT0B = ~CLKOUT0;
    assign {CLKOUT1, CLKOUT1B, CLKOUT2, CLKOUT2B, CLKOUT3, CLKOUT3B, CLKOUT4, CLKOUT5, CLKOUT6} = 9'b0;
    assign CLKFBOUTB = ~CLKFBOUT;

    real vco, out_mhz, half;
    reg  ok = 1;
    initial begin
        if (CLKIN1_PERIOD <= 0.0) begin
            $display("MMCM ERROR: CLKIN1_PERIOD is not set (125 MHz input: 8.0)"); ok = 0;
        end else begin
            vco = 1000.0 / CLKIN1_PERIOD * CLKFBOUT_MULT_F / DIVCLK_DIVIDE;
            out_mhz = vco / CLKOUT0_DIVIDE_F;
            $display("MMCM: CLKIN1 %0.1f MHz x CLKFBOUT_MULT_F %0.3f / DIVCLK_DIVIDE %0d = VCO %0.1f MHz; / CLKOUT0_DIVIDE_F %0.3f = CLKOUT0 %0.3f MHz",
                     1000.0 / CLKIN1_PERIOD, CLKFBOUT_MULT_F, DIVCLK_DIVIDE, vco, CLKOUT0_DIVIDE_F, out_mhz);
            if (vco < 600.0 || vco > 1200.0) begin
                $display("MMCM ERROR: the VCO must be between 600 and 1200 MHz; this one never locks"); ok = 0;
            end
        end
        half = (out_mhz > 0) ? 500.0 / out_mhz : 10.0;
    end

    // the output clock (the real one starts glitchy; LOCKED says when it can be trusted)
    always begin
        #(half);
        if (ok && !RST && !PWRDWN) CLKOUT0 = ~CLKOUT0;
    end

    // feedback: CLKFBOUT must come back to CLKFBIN (directly or through a BUFG)
    always @(CLKIN1) CLKFBOUT = CLKIN1;

    integer edges = 0, fb_edges = 0;
    always @(posedge CLKFBIN) fb_edges = fb_edges + 1;
    always @(posedge CLKIN1 or posedge RST) begin
        if (RST) begin edges <= 0; LOCKED <= 0; end
        else begin
            if (edges < 1000) edges <= edges + 1;
            if (edges == 200) begin
                if (fb_edges < 100)
                    $display("MMCM ERROR: CLKFBIN is not connected to CLKFBOUT, so the MMCM cannot lock");
                else if (ok) LOCKED <= 1;
            end
        end
    end
    // tell the testbench (tb_fpga_top, or the one named by +define+TB_TOP=...) about LOCKED
    always @(LOCKED) `TB_TOP.mmcm_locked = LOCKED;
endmodule

module BUFG (input I, output O);
    assign O = I;
endmodule
