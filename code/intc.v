module intc (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    input      [31:0] src,
    output            irq
);

    reg     [31:0] enable;
    wire    [31:0] active;
    reg     [ 4:0] id;
    integer        i;

    assign active = enable & src;
    assign irq    = |active;

    always @(posedge clk) begin
        if (reset) enable <= 32'h6;
        else if (sel & we & (addr == 4'h4)) enable <= wdata;
    end

    always @(*) begin
        id = 0;
        for (i = 31; i > 0; i = i - 1) if (active[i]) id = i[4:0];
    end

    always @(*) begin
        case (addr)
            4'h0: rdata = src;
            4'h4: rdata = enable;
            4'h8: rdata = {27'h0, id};
            default: rdata = 32'b0;
        endcase
    end

endmodule
