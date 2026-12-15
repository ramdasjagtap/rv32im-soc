module gpio #(
    parameter N = 32,
    parameter DB_TICK = 50000
) (
    input              clk,
    reset,
    input              sel,
    we,
    input      [  5:0] addr,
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
    reg [N-1:0] db_r;
    reg [N-1:0] smp0, smp1, smp2;
    reg  [N-1:0] in_db;
    reg  [ 15:0] tick_cnt;
    wire         tick;
    wire [N-1:0] in_c;

    assign tick = (tick_cnt == (DB_TICK - 1));
    assign in_c = (db_r & in_db) | (~db_r & in_s);
    assign rise = in_c & (~in_prev);
    assign clr  = (sel && we && addr == 6'h10) ? wdata[N-1:0] : {N{1'b0}};

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            out_r    <= 0;
            dir_r    <= 0;
            in_s0    <= 0;
            in_s     <= 0;
            in_prev  <= 0;
            en_r     <= 0;
            pend_r   <= 0;
            db_r     <= 0;
            smp0     <= 0;
            smp1     <= 0;
            smp2     <= 0;
            in_db    <= 0;
            tick_cnt <= 0;
        end else begin
            in_s0    <= pin_in;
            in_s     <= in_s0;
            in_prev  <= in_c;
            tick_cnt <= tick ? 0 : tick_cnt + 1;
            pend_r   <= (pend_r & (~clr)) | (rise & en_r);
            if (tick) begin
                smp0 <= in_s;
                smp1 <= smp0;
                smp2 <= smp1;
            end
            in_db <= (smp0 & smp1 & smp2) | (in_db & (smp0 | smp1 | smp2));
            if (we && sel) begin
                case (addr)
                    6'h00:   out_r <= wdata[N-1:0];  // OUT
                    6'h08:   dir_r <= wdata[N-1:0];  // DIR
                    6'h0C:   en_r <= wdata[N-1:0];
                    6'h14:   out_r <= out_r | wdata[N-1:0];
                    6'h18:   out_r <= out_r & (~wdata[N-1:0]);
                    6'h1c:   out_r <= out_r ^ wdata[N-1:0];
                    6'h20:   db_r <= wdata[N-1:0];
                    default: ;
                endcase
            end
        end
    end

    assign pin_out = out_r;
    assign pin_dir = dir_r;

    always @(*) begin
        case (addr)
            6'h00:   rdata = out_r;
            6'h04:   rdata = in_c;
            6'h08:   rdata = dir_r;
            6'h0C:   rdata = en_r;
            6'h10:   rdata = pend_r;
            6'h20:   rdata = db_r;
            default: rdata = 32'h0;
        endcase
    end

    assign irq = |(pend_r & en_r);

endmodule
