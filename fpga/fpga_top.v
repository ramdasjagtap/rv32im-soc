module fpga_top #(
    parameter HEARTBEAT_BIT = 25,
    TEXT_HEX = "rv32i_test.hex",
    DATA_HEX = ""
) (
    input        sysclk,    // pin H16 system clock 125HMz
    input        btn0,      // reset button
    input        uart_rx,
    output       uart_tx,
    output [3:0] led,       // led for debugging
    input  [3:1] btn,
    input  [1:0] sw,
    output [2:0] led4,
    output [2:0] led5,
    output       spi_sclk,
    output       spi_cs_n,
    output       spi_mosi,
    input        spi_miso,
    inout        i2c_scl,
    inout        i2c_sda,
    output       pwm_pin
);

    localparam CLKS_PER_BIT = 434;

    wire arst;
    reg r1, r2;
    wire [31:0] io_addr, io_wdata, io_rdata;
    wire scl_o, sda_o;

    reg [31:0] cycles;
    reg code0, done;
    wire clk, locked;
    wire reset, io_we;
    reg led3;
    wire [31:0] gpio_in, gpio_out, gpio_dir;
    wire [31:0] drive;
    wire i2c_scl_o, i2c_sda_i, i2c_sda_o;
    wire [3:0] pwm_out, pwm_en;

    assign drive    = gpio_out & gpio_dir;
    assign led4     = (drive[10:8] & (~pwm_en[2:0])) | pwm_out[2:0];
    assign pwm_pin  = pwm_out[3];
    assign led5     = drive[13:11];
    assign reset    = r2;
    assign io_rdata = 0;
    assign arst     = btn0 | ~locked;
    assign gpio_in  = {18'b0, drive[13:11], drive[10:8], 3'b0, sw[1:0], btn[3:1]};
    assign i2c_scl  = i2c_scl_o ? 1'bz : 1'b0;
    assign i2c_sda  = i2c_sda_o ? 1'bz : 1'b0;

    always @(posedge clk) begin
        if (reset) led3 <= 0;
        else if (io_we && io_addr[3:0] == 4'hC) led3 <= io_wdata[0];
    end

    always @(posedge clk or posedge arst) begin
        if (arst) begin
            r1 <= 1;
            r2 <= 1;
        end else begin
            r1 <= 0;
            r2 <= r1;
        end
    end

    assign led[0] = cycles[HEARTBEAT_BIT];
    assign led[1] = ~reset;
    assign led[2] = done;
    assign led[3] = led3;

    always @(posedge clk) begin
        if (reset) cycles <= 0;
        else cycles <= cycles + 1;
    end

    always @(posedge clk) begin
        if (reset) begin
            done  <= 0;
            code0 <= 0;
        end else if (io_we && (io_addr[3:0] == 4'h4)) begin
            done  <= 1;
            code0 <= io_wdata[0];
        end
    end

    // need to divide the clock
    wire clkfb, clk_unbuf;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(8),
        .DIVCLK_DIVIDE(1),
        .CLKFBOUT_MULT_F(8),
        .CLKOUT0_DIVIDE_F(20)
    ) mmcm (
        .CLKIN1(sysclk),
        .CLKFBIN(clkfb),
        .CLKFBOUT(clkfb),
        .CLKOUT0(clk_unbuf),
        .LOCKED(locked),
        .RST(1'b0),
        .PWRDWN(1'b0)
    );

    BUFG bufg (
        .I(clk_unbuf),
        .O(clk)
    );

    soc #(
        .CLKS_PER_BIT(CLKS_PER_BIT),
        .TEXT_HEX(TEXT_HEX),
        .DATA_HEX(DATA_HEX)
    ) u_soc (
        .clk(clk),
        .reset(reset),
        .io_we(io_we),
        .io_addr(io_addr),
        .io_wdata(io_wdata),
        .io_rdata(io_rdata),
        .uart_tx(uart_tx),
        .uart_rx(uart_rx),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_dir(gpio_dir),
        .spi_sclk(spi_sclk),
        .spi_cs_n(spi_cs_n),
        .spi_mosi(spi_mosi),
        .spi_miso(spi_miso),
        .i2c_sda_i(i2c_sda),
        .i2c_sda_o(i2c_sda_o),
        .i2c_scl_o(i2c_scl_o),
        .pwm_out(pwm_out),
        .pwm_en(pwm_en)
    );


endmodule
