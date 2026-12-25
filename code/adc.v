module adc (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 5:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            irq,

    input             eoc,
    input      [ 4:0] channel,
    output reg        den,
    output reg [ 6:0] daddr,
    input             drdy,
    input      [15:0] dout
);

    reg [11:0] result[0:6];
    reg [2:0] idx, cur;
    reg known;
    reg new_r, ie;
    integer i;


    always @(*) begin
        known = 1;
        case (channel)
            5'd17: idx = 0;  // A0
            5'd25: idx = 1;  // A1
            5'd22: idx = 2;  // A2
            5'd31: idx = 3;  // A3
            5'd21: idx = 4;  // A4
            5'd29: idx = 5;  // A5
            5'd0:  idx = 6;  // temperature
            default: begin
                idx   = 0;
                known = 0;
            end
        endcase
    end

    assign irq = new_r & ie;

    always @(posedge clk) begin
        if (reset) begin
            den   <= 0;
            daddr <= 0;
            cur   <= 0;
            new_r <= 0;
            ie    <= 0;
            for (i = 0; i < 7; i = i + 1) result[i] <= 0;
        end else begin
            den <= eoc & known;
            if (eoc & known) begin
                daddr <= {2'b00, channel};
                cur   <= idx;
            end

            if (sel & we & (addr == 6'h00) & wdata[0]) new_r <= 0;
            if (sel & we & (addr == 6'h04)) ie <= wdata[0];

            if (drdy) begin
                result[cur] <= dout[15:4];
                if (cur == 0) new_r <= 1;
            end
        end
    end

    always @(*) begin
        if (addr == 6'h00) rdata = {31'b0, new_r};
        else if (addr == 6'h04) rdata = {31'b0, ie};
        else if (addr >= 6'h10 && addr < 6'h2C) rdata = {20'b0, result[addr[5:2]-4]};
        else rdata = 32'b0;
    end

endmodule
