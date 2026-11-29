module timer (
    input             clk,
    reset,
    input             sel,
    we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            irq
);

    reg [63:0] mtime, mtimecmp;

    assign irq = (mtime >= mtimecmp);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            mtime    <= 64'h0;
            mtimecmp <= 64'hFFFF_FFFF_FFFF_FFFF;
        end else begin
            mtime <= mtime + 1;
            if (sel & we) begin
                case (addr)
                    4'h8: mtimecmp[31:0] <= wdata;
                    4'hC: mtimecmp[63:32] <= wdata;
                    default: ;
                endcase
            end
        end
    end

    always @(*) begin
        case (addr)
            4'h0: rdata = mtime[31:0];
            4'h4: rdata = mtime[63:32];
            4'h8: rdata = mtimecmp[31:0];
            4'hC: rdata = mtimecmp[63:32];
            default: rdata = 32'h0;
        endcase
    end

endmodule
