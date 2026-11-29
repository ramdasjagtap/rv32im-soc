module addr_decoder (
    input  wire [31:0] addr,
    output wire        is_ram,
    output wire        is_io,
    output wire        is_uart,
    output wire        is_imem,
    output wire        is_timer
);

    assign is_ram   = (addr[31:14] == 18'h00004);
    assign is_io    = ((addr[31:28] == 4'h1) & (addr[31:12] != 20'h10001));
    assign is_uart  = (addr[31:12] == 20'h10001);
    assign is_imem  = (addr[31:11] == 21'h0);
    assign is_timer = (addr[31:12] == 20'h10002);

endmodule
