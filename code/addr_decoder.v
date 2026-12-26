module addr_decoder (
    input  wire [31:0] addr,
    output wire        is_ram,
    output wire        is_io,
    output wire        is_uart,
    output wire        is_imem,
    output wire        is_timer,
    output wire        is_gpio,
    output wire        is_spi,
    output wire        is_i2c,
    output wire        is_intc,
    output wire        is_pwm,
    output wire        is_adc,
    output wire        is_dma
);

    assign is_ram   = (addr[31:16] == 16'h0001);
    assign is_io    = ((addr[31:12] == 20'h10000) & ~is_gpio);
    assign is_uart  = (addr[31:12] == 20'h10001);
    assign is_imem  = (addr[31:16] == 16'h0000);
    assign is_timer = (addr[31:12] == 20'h10002);
    assign is_gpio  = (addr[31:12] == 20'h10003);
    assign is_spi   = (addr[31:12] == 20'h10004);
    assign is_i2c   = (addr[31:12] == 20'h10005);
    assign is_intc  = (addr[31:12] == 20'h10006);
    assign is_pwm   = (addr[31:12] == 20'h10007);
    assign is_adc   = (addr[31:12] == 20'h10008);
    assign is_dma   = (addr[31:12] == 20'h10009);

endmodule
