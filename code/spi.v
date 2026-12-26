module spi (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            sclk,
    output            mosi,
    output            cs_n,
    input             miso,
    output            irq,
    output            ready
);

    reg cpol, cpha;
    reg [7:0] div;
    reg       cs_r;
    reg       busy;

    reg [7:0] div_cnt;
    reg [3:0] edge_cnt;
    reg       sclk_i;
    reg [7:0] tx_sh;
    reg [7:0] rx_sh;
    wire start, sample, shift;
    reg  done;  // a transfer has ended 
    reg  ie;  // interrupt enable 
    wire last;
    wire clr;

    assign start  = (sel & we & (addr == 0) & (~busy));
    assign sample = ~(edge_cnt[0] ^ cpha);
    assign shift  = (~sample) & (~(cpha & (edge_cnt == 0)));
    assign last   = busy & (edge_cnt == 15) & (div == div_cnt);
    assign clr    = sel & we & (addr == 4'h4) & wdata[1];
    assign irq    = done & ie;
    assign ready  = ~busy;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            edge_cnt <= 0;
            sclk_i   <= 0;
            tx_sh    <= 0;
            rx_sh    <= 0;
            div      <= 24;
            cs_r     <= 1;
            busy     <= 0;
            div_cnt  <= 0;
            cpha     <= 0;
            cpol     <= 0;
            done     <= 0;
            ie       <= 0;
        end else begin
            done <= (done & ~clr & ~start) | last;
            if (sel & we) begin
                case (addr)
                    4'h8: begin
                        cpha <= wdata[0];
                        cpol <= wdata[1];
                        ie   <= wdata[2];
                        div  <= wdata[15:8];
                    end
                    4'hC: begin
                        cs_r <= wdata[0];
                    end
                    default: ;
                endcase
            end
            if (start) begin
                tx_sh    <= wdata[7:0];
                busy     <= 1;
                div_cnt  <= 0;
                edge_cnt <= 0;
                sclk_i   <= 0;
            end else if (busy) begin
                if (div == div_cnt) begin
                    div_cnt <= 0;
                    sclk_i  <= ~sclk_i;
                    if (sample) rx_sh <= {rx_sh[6:0], miso};
                    if (shift) tx_sh <= {tx_sh[6:0], 1'b0};
                    edge_cnt <= edge_cnt + 1;
                    if (edge_cnt == 15) busy <= 0;
                end else begin
                    div_cnt <= div_cnt + 1;
                end
            end
        end
    end

    assign sclk = sclk_i ^ cpol;
    assign mosi = tx_sh[7];
    assign cs_n = cs_r;

    always @(*) begin
        case (addr)
            4'h0: rdata = {24'h0, rx_sh};
            4'h4: rdata = {30'h0, done, busy};
            4'h8: rdata = {16'h0, div, 5'b0, ie, cpol, cpha};
            4'hc: rdata = {31'h0, cs_r};
            default: rdata = 32'h0;
        endcase
    end

endmodule
