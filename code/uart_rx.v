module uart_rx(
    input clk_3125,
    input rx,
    output reg [7:0] rx_msg,
    output reg rx_parity,
    output reg rx_complete
    );

parameter IDLE = 0;
parameter BUSY = 1;

reg [15:0] counter;
reg [3:0] i;
reg [0:10] data;
reg parity;
reg state;

// clock cylces per bit.
parameter cpb = 27;

initial begin
    parity = 0;
    counter = 0;
    i = 0;
    data = 0;
    rx_msg = 0;
    rx_parity = 0;
    rx_complete = 0;
    data = 0;
    state = IDLE;
end

always @(posedge clk_3125) begin
    case(state)
        IDLE: begin
            if(rx == 0)
                state = BUSY;
            else
                state = IDLE;
        end
        BUSY: begin
            if(counter < cpb) begin 
                data[i] = rx;
                rx_complete = 0;
            end else if(counter == cpb) begin 
                counter = 0;
                i = i + 1;
                if(i == 11) begin 
                    parity = (^data[1:8]) ? 1'b1 : 1'b0;
                    rx_parity = data[9];
                    if(parity == data[9]) begin 
                        rx_msg = data[1:8]; // desired
                    end else begin 
                        rx_msg = 8'h3F; // "?"
                    end
                    rx_complete = 1;
                    i = 0;
                end else if(data == 0) begin
                    rx_complete = 0;
                end
            end
            counter = counter + 1;
        end
    endcase
end

endmodule
