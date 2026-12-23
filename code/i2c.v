module i2c #(
    parameter QUARTER = 125
) (

    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            scl_o,
    output            sda_o,
    input             sda_i,
    output            irq
);

    reg  [7:0] data_r;  // the byte to send 
    wire       start;
    wire       busy;
    wire       nack;
    wire [7:0] dout;
    reg        busy_d;  // old busy 
    reg        done;  // a cmd has ended
    reg        ie;  // interrupt enable
    wire       finished;  // 1 for one clock, when busy falls
    wire       clr;  // cpu writes 1 to DONE

    assign finished = busy_d & (~busy);
    assign start    = sel & we & (addr == 4'h8) & (~busy);
    assign clr      = sel & we & (addr == 4'hC) & wdata[1];
    assign irq      = done & ie;

    always @(posedge clk) begin
        if (reset) data_r <= 0;
        else if (sel & we & (addr == 4'h0)) data_r <= wdata[7:0];
    end

    always @(posedge clk) begin
        if (reset) begin
            busy_d <= 0;
            done   <= 0;
            ie     <= 0;
        end else begin
            busy_d <= busy;
            done   <= (done & ~clr & ~start) | finished;
            if (sel & we & (addr == 4'hC)) ie <= wdata[0];
        end
    end

    i2c_master #(
        .QUARTER(QUARTER)
    ) im (
        .clk  (clk),
        .reset(reset),
        .start(start),
        .cmd  (wdata[1:0]),
        .data (data_r),
        .ack  (wdata[2]),
        .busy (busy),
        .dout (dout),
        .nack (nack),
        .scl_o(scl_o),
        .sda_o(sda_o),
        .sda_i(sda_i)
    );

    always @(*) begin
        case (addr)
            4'h0: rdata = {24'b0, dout};
            4'h4: rdata = {30'b0, nack, busy};
            4'hC: rdata = {30'b0, done, ie};
            default: rdata = 32'b0;
        endcase
    end

endmodule
