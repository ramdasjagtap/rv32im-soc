module uart #(
    parameter CLKS_PER_BIT = 868
) (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            tx,
    input             rx,
    output            irq,
    output            ready
);

    reg        rx_valid;
    wire       start;
    wire       valid;
    wire       tx_busy;
    wire [7:0] rx_data;

    assign irq   = rx_valid;
    assign start = sel & we & (addr == 0) & (~tx_busy);
    assign ready = ~tx_busy;

    always @(posedge clk or posedge reset) begin
        if (reset) rx_valid <= 1'b0;
        else if (valid) rx_valid <= 1'b1;
        else if (sel & we & (addr == 4'h4) & wdata[1]) rx_valid <= 1'b0;
    end

    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) txu (
        .clk(clk),
        .reset(reset),
        .start(start),
        .data(wdata[7:0]),
        .tx(tx),
        .busy(tx_busy)
    );

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) rxu (
        .clk(clk),
        .reset(reset),
        .valid(valid),
        .rx(rx),
        .data(rx_data)
    );

    always @(*) begin
        case (addr)
            4'h0: rdata = 32'b0;
            4'h4: rdata = {30'b0, rx_valid, tx_busy};
            4'h8: rdata = {24'b0, rx_data};
            default: rdata = 32'b0;
        endcase
    end

endmodule
