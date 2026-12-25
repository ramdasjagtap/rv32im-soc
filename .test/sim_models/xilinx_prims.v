// xilinx_prims.v - simple SIMULATION stand-ins for the three Xilinx primitives that
// fpga/fpga_top.v uses. Vivado has the real ones; Icarus Verilog does not.
// Only for .test/tb_fpga_top.v: never synthesise this file.
//
//   MMCME2_BASE  CLKOUT0 = CLKIN1 x CLKFBOUT_MULT_F / DIVCLK_DIVIDE / CLKOUT0_DIVIDE_F
//                LOCKED goes to 1 some time after the input clock runs (and RST = 0)
//                It checks what the real one requires: VCO 600..1200 MHz,
//                CLKFBOUT connected back to CLKFBIN.
//   BUFG         a wire
//   XADC         the analog-to-digital converter (step 16a-3), only the mode used here:
//                continuous sequence, unipolar, no averaging. A digital simulator has no
//                voltages, so: level[c] is the 12-bit value channel c would measure while its
//                P pin is 1 and its N pin is 0; with P = 0 (grounded) it measures 0.
//                level[] starts at FFF (3.3 V); level[0], the temperature, at 9A8 (31 C).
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

module XADC #(
    parameter [15:0] INIT_40 = 0, INIT_41 = 0, INIT_42 = 16'h0800, INIT_48 = 0, INIT_49 = 0,
    parameter [15:0] INIT_4A = 0, INIT_4B = 0, INIT_4C = 0, INIT_4D = 0, INIT_4E = 0, INIT_4F = 0
) (
    input         DCLK, RESET, DEN, DWE, CONVST, CONVSTCLK, VP, VN,
    input  [ 6:0] DADDR,
    input  [15:0] DI, VAUXP, VAUXN,
    output reg [15:0] DO = 0,
    output reg    DRDY = 0, EOC = 0, EOS = 0,
    output reg [4:0] CHANNEL = 0,
    output        BUSY, OT, JTAGBUSY, JTAGLOCKED, JTAGMODIFIED,
    output [ 4:0] MUXADDR,
    output [ 7:0] ALM
);
    assign {BUSY, OT, JTAGBUSY, JTAGLOCKED, JTAGMODIFIED, MUXADDR, ALM} = 0;
    reg [11:0] level [0:31];
    reg [15:0] result [0:31];
    reg [31:0] seq;                       // seq[c] = 1: channel c is in the sequence
    integer i, ch, count, n_try;
    integer div;
    reg ok = 1;
    initial begin
        for (i = 0; i < 32; i = i + 1) begin level[i] = 12'hFFF; result[i] = 0; end
        level[0] = 12'h9A8;
        // 48h: bit 0 = channel 8 (calibration), bit 8 = channel 0 (temperature). 49h: VAUX 0..15
        seq = {INIT_49, 7'b0, INIT_48[0], 7'b0, INIT_48[8]};
        div = (INIT_42[15:8] < 2) ? 2 : INIT_42[15:8];
        if (INIT_41[15:12] != 4'b0010) begin
            $display("XADC ERROR: INIT_41[15:12] = %b is not the continuous sequence mode (0010)", INIT_41[15:12]); ok = 0;
        end
        if (seq == 0) begin $display("XADC ERROR: no channel selected (INIT_48, INIT_49)"); ok = 0; end
    end

    // calibration first, then the temperature, then VAUX 0..15, and around again.
    // 26 ADC clocks per conversion; CHANNEL shows the converted channel from its EOC on
    function integer next(input integer c);
        begin
            next = c; n_try = 0;
            while (n_try == 0 || !seq[next]) begin
                next  = (next == 8) ? 0 : (next == 0) ? 16 : (next == 31) ? 8 : next + 1;
                n_try = n_try + 1;
            end
        end
    endfunction

    always @(posedge DCLK or posedge RESET) begin
        if (RESET) begin count <= 0; ch <= 31; EOC <= 0; CHANNEL <= 0; end
        else if (ok) begin
            EOC <= 0;
            if (count == 26 * div - 1) begin
                count   <= 0;
                ch      <= next(ch);
                CHANNEL <= next(ch);
                EOC     <= 1;
                if (next(ch) >= 16)
                    result[next(ch)] <= {(VAUXP[next(ch) - 16] === 1'b1 && VAUXN[next(ch) - 16] === 1'b0) ? level[next(ch)] : 12'h0, 4'h7};
                else result[next(ch)] <= {level[next(ch)], 4'h7};
            end else count <= count + 1;
        end
    end

    // the DRP port: DEN for one clock, the answer 4 clocks later; DO is only good with DRDY
    reg [2:0] wait_n = 0;
    reg [6:0] a = 0;
    always @(posedge DCLK) begin
        DRDY <= 0; DO <= 16'hDEAD;
        if (DEN === 1'b1) begin a <= DADDR; wait_n <= 4; end
        else if (wait_n != 0) begin
            wait_n <= wait_n - 1;
            if (wait_n == 1) begin DRDY <= 1; DO <= (a < 32) ? result[a[4:0]] : 16'h0; end
        end
    end
endmodule
