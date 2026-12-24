module pwm (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 4:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output     [ 3:0] pwm_out,
    output     [ 3:0] pwm_en
);

    reg [31:0] period, period_s;
    reg [31:0] duty[0:3], duty_s[0:3];
    reg     [31:0] cnt;
    reg     [ 3:0] en;
    wire           last;
    integer        i;

    assign last = (cnt == (period_s - 1));

    always @(posedge clk) begin
        if (reset) begin
            period   <= 50000;
            period_s <= 50000;
            cnt      <= 0;
            en       <= 0;
            for (i = 0; i < 4; i = i + 1) begin
                duty_s[i] <= 0;
                duty[i]   <= 0;
            end
        end else begin
            if (sel & we) begin
                case (addr)
                    5'h00: period <= wdata;
                    5'h04: en <= wdata[3:0];
                    5'h10, 5'h14, 5'h18, 5'h1C: duty[addr[3:2]] <= wdata;
                    default: ;
                endcase
            end
            if (last | (en == 0)) begin
                cnt      <= 0;
                period_s <= period;
                for (i = 0; i < 4; i = i + 1) duty_s[i] <= duty[i];
            end else cnt <= cnt + 1;
        end
    end


    genvar g;
    generate
        for (g = 0; g < 4; g = g + 1) begin : ch
            assign pwm_out[g] = en[g] & (cnt < duty_s[g]);
        end
    endgenerate

    assign pwm_en = en;

    always @(*) begin
        case (addr)
            5'h00: rdata = period;
            5'h04: rdata = {28'b0, en};
            5'h10, 5'h14, 5'h18, 5'h1C: rdata = duty[addr[3:2]];
            default: rdata = 32'b0;
        endcase
    end

endmodule
