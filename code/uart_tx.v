module uart_tx(
    input clk_3125,
    input parity_type,tx_start,
    input [7:0] data,
    output reg tx, tx_done
);

/*  Parameters for UART Transmission
    baud rate = 115200 // Default BM tx, rx is set to this baud rate
    clocks per bit (cpb) = (3125*10^3)/115200 = 27
    start_bit = 0
    stop_bit = 1
    1 start & stop bit & 1 parity bit */

// time required to transmit 1 bit = 320 * 27 = 8640ns.

// Required Parameters for the state machine is defined below
parameter   idle = 3'b000, start = 3'b001,
            tx_msg = 3'b010, tx_parity = 3'b011,
            stop = 3'b100;

// clock cycles per bit.
parameter cpb = 27;

// declaring registers
reg [5:0] counter;
reg [2:0] present, index;
reg parity_bit;

initial begin
    counter = 0;
    present = idle;
    index = 0;
    tx = 1;
    tx_done = 0;
end

always @(posedge clk_3125) begin
        counter = counter + 1'b1;
        case (present)
            // idle state.
            idle: begin
                if(tx_start == 1'b1) begin
                     present <= start;
                     tx = 1'b0;
                end else begin
                    present <= idle;
                    tx_done <= 1'b0;
                    tx = 1'b1;
                    counter = 0;
                end
            end

            // Sending Start Bit
            start: begin
                if (counter < cpb) tx = 1'b0;
                else begin
                    counter = 0; present <= tx_msg;
                    case(parity_type)
                      0: parity_bit = (^data);        // even parity.
                      1: parity_bit = ~(^data);       // odd parity.
                    endcase
                end
                end

            // send message
            tx_msg: begin
                if (counter < cpb) tx = data[7-index];
                else if(index < 8) begin
                    counter = 0;
                    if (index != 7) index = index + 1'b1;
                    else begin
                        counter = 0;
                        index = 0;
                        present <= tx_parity;
                    end
                end
            end

            // parity bit
            tx_parity: begin
                if(counter < cpb) tx = parity_bit;
                else begin
                    counter = 0;
                    present <= stop;
                end
            end

            // Sending Stop Bit
            stop: begin
                if (counter < cpb) tx = 1'b1;
                else begin
                    counter = 0;
                    present <= idle;
                    tx_done <= 1'b1;
                end
            end

            default: begin
                tx = 1'b1;
                present <= idle;
            end
        endcase
    end

endmodule

