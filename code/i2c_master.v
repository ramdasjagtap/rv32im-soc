module i2c_master #(
    parameter QUARTER = 125  //  4*125 = 500 cycles per bit : 100kHz
) (
    input            clk,
    input            reset,
    input            start,
    input      [1:0] cmd,
    input      [7:0] data,
    input            ack,
    output           busy,
    output     [7:0] dout,
    output           nack,
    output reg       scl_o,
    output reg       sda_o,
    input            sda_i
);

    localparam CMD_START = 2'd0, CMD_STOP = 2'd1, CMD_WRITE = 2'd2, CMD_READ = 2'd3;
    localparam idle = 2'd0, state_start = 2'd1, state_stop = 2'd2, state_byte = 2'd3;


    reg [1:0] present;
    reg [9:0] counter;  // clock cycles inside a quarter
    reg [1:0] q;  // the quarter: 0,1,2,3
    reg [8:0] tx, rx;
    reg [3:0] index;
    reg sda_s0, sda_s1;

    assign busy = !(present == idle);
    assign nack = rx[0];

    always @(posedge clk) begin
        sda_s0 <= sda_i;
        sda_s1 <= sda_s0;
    end

    always @(posedge clk) begin
        if (reset) begin
            present <= idle;
            counter <= 0;
            q       <= 0;
            scl_o   <= 1;
            sda_o   <= 1;
            tx      <= 9'h1FF;
            rx      <= 0;
            index   <= 0;
        end else begin
            case (present)
                idle: begin
                    counter <= 0;
                    q       <= 0;
                    index   <= 0;
                    if (start && cmd == CMD_START) present <= state_start;
                    if (start && cmd == CMD_WRITE) begin
                        present <= state_byte;
                        tx      <= {data, 1'b1};
                    end
                    if (start && cmd == CMD_READ) begin
                        present <= state_byte;
                        tx      <= {8'hFF, ~ack};
                    end
                    if (start && cmd == CMD_STOP) present <= state_stop;
                end

                state_start: begin
                    case (q)
                        2'd0: begin
                            scl_o <= 0;
                            sda_o <= 1;
                        end
                        2'd1: begin
                            scl_o <= 1;
                            sda_o <= 1;
                        end
                        2'd2: begin
                            scl_o <= 1;
                            sda_o <= 0;
                        end
                        2'd3: begin
                            scl_o <= 0;
                            sda_o <= 0;
                        end
                    endcase
                    if (counter == QUARTER - 1) begin
                        counter <= 0;
                        q       <= q + 1;
                        if (q == 3) present <= idle;
                    end else counter <= counter + 1;
                end

                state_byte: begin
                    case (q)
                        2'd0: scl_o <= 0;
                        2'd1: scl_o <= 1;
                        2'd2: scl_o <= 1;
                        2'd3: scl_o <= 0;
                    endcase
                    sda_o <= tx[8];
                    if (counter == QUARTER - 1) begin
                        counter <= 0;
                        q       <= q + 1;
                        if (q == 2) rx <= {rx[7:0], sda_s1};
                        if (q == 3) begin
                            tx    <= {tx[7:0], 1'b1};
                            index <= index + 1;
                            if (index == 8) present <= idle;
                        end
                    end else counter <= counter + 1;
                end

                state_stop: begin
                    case (q)
                        2'd0: begin
                            scl_o <= 0;
                            sda_o <= 0;
                        end
                        2'd1: begin
                            scl_o <= 1;
                            sda_o <= 0;
                        end
                        2'd2: begin
                            scl_o <= 1;
                            sda_o <= 1;
                        end
                        2'd3: begin
                            scl_o <= 1;
                            sda_o <= 1;
                        end
                    endcase
                    if (counter == QUARTER - 1) begin
                        counter <= 0;
                        q       <= q + 1;
                        if (q == 3) present <= idle;
                    end else counter <= counter + 1;
                end

                default: present <= idle;
            endcase
        end
    end
    assign dout = rx[8:1];
endmodule
