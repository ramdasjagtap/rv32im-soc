module gpio #(
    parameter N = 32
) (
    input              clk,
    reset,
    input              sel,
    we,
    input      [  4:0] addr,
    input      [ 31:0] wdata,
    output reg [ 31:0] rdata,
    input      [N-1:0] pin_in,
    output     [N-1:0] pin_out,
    output     [N-1:0] pin_dir,
    output             irq
);


    reg [N-1:0] out_r, dir_r;
    reg [N-1:0] in_s0, in_s;
    reg [N-1:0] in_prev, en_r, pend_r;
    wire [N-1:0] rise, clr;

    assign rise = in_s & (~in_prev);
    assign clr  = (sel && we && addr == 5'h10) ? wdata[N-1:0] : {N{1'b0}};

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            out_r   <= 0;
            dir_r   <= 0;
            in_s0   <= 0;
            in_s    <= 0;
            in_prev <= 0;
            en_r    <= 0;
            pend_r  <= 0;
        end else begin
            in_s0   <= pin_in;
            in_s    <= in_s0;
            in_prev <= in_s;
            pend_r  <= (pend_r & (~clr)) | (rise & en_r);
            if (we && sel) begin
                case (addr)
                    5'h00:   out_r <= wdata[N-1:0];  // OUT
                    5'h08:   dir_r <= wdata[N-1:0];  // DIR
                    5'h0C:   en_r <= wdata[N-1:0];
                    5'h14:   out_r <= out_r | wdata[N-1:0];
                    5'h18:   out_r <= out_r & (~wdata[N-1:0]);
                    5'h1c:   out_r <= out_r ^ wdata[N-1:0];
                    default: ;
                endcase
            end
        end
    end

    assign pin_out = out_r;
    assign pin_dir = dir_r;

    always @(*) begin
        case (addr)
            5'h00:   rdata = out_r;
            5'h04:   rdata = in_s;
            5'h08:   rdata = dir_r;
            5'h0C:   rdata = en_r;
            5'h10:   rdata = pend_r;
            default: rdata = 32'h0;
        endcase
    end

    assign irq = |(pend_r & en_r);

endmodule
