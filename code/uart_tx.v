module uart_tx #(parameter CLKS_PER_BIT = 868)(
    input clk,
    input reset,
    input parity_type,start,
    input [7:0] data,
    output reg tx, tx_done,
    output reg busy
);

/*  Parameters for UART Transmission
    baud rate = 115200 // Default BM tx, rx is set to this baud rate
    clocks per bit (CLKS_PER_BIT) = (3125*10^3)/115200 = 27
    start_bit = 0
    stop_bit = 1
    1 start & stop bit & 1 parity bit */

// time required to transmit 1 bit = 320 * 27 = 8640ns.

// Required Parameters for the state machine is defined below
parameter   idle = 3'b000, state_start = 3'b001,
            tx_msg = 3'b010, tx_parity = 3'b011,
            stop = 3'b100;

// declaring registers
localparam WIDTH = $clog2(CLKS_PER_BIT);
reg [WIDTH-1:0] counter;
reg [2:0] present, index;
reg [7:0] reg_temp;
reg parity_bit;

always @(posedge clk or posedge reset) begin
	if(reset) begin
		counter <= 0;
		present <= idle;
		index <= 0;
		tx <= 1;
		tx_done <= 0;
		busy <= 0;
	end else begin
        counter <= counter + 1'b1;
        case (present)
            // idle state.
            idle: begin
                if(start == 1'b1) begin
                     reg_temp <= data;
			present <= state_start;
			busy <= 1;
                     tx <= 1'b0;
                end else begin
                    present <= idle;
                    tx_done <= 1'b0;
                    tx <= 1'b1;
                    counter <= 0;
                end
            end

            // Sending Start Bit
            state_start: begin
                if (counter < CLKS_PER_BIT) tx <= 1'b0;
                else begin
                    counter <= 0; present <= tx_msg;
                    case(parity_type)
                      0: parity_bit <= (^reg_temp);        // even parity.
                      1: parity_bit <= ~(^reg_temp);       // odd parity.
                    endcase
                end
                end

            // send message
            tx_msg: begin
                if (counter < CLKS_PER_BIT) tx <= reg_temp[7-index];
                else if(index < 8) begin
                    counter <= 0;
                    if (index != 7) index <= index + 1'b1;
                    else begin
                        counter <= 0;
                        index <= 0;
                        present <= tx_parity;
                    end
                end
            end

            // parity bit
            tx_parity: begin
                if(counter < CLKS_PER_BIT) tx <= parity_bit;
                else begin
                    counter <= 0;
                    present <= stop;
                end
            end

            // Sending Stop Bit
            stop: begin
                if (counter < CLKS_PER_BIT) tx <= 1'b1;
                else begin
                    counter <= 0;
                    present <= idle;
                    tx_done <= 1'b1;
		    busy <= 0;
                end
            end

            default: begin
                tx <= 1'b1;
                present <= idle;
            end
        endcase
    end
    end

endmodule

