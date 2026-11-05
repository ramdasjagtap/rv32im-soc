module uart_tx #(parameter CLKS_PER_BIT = 868)(
    input clk,
    input reset,
    input start,
    input [7:0] data,
    output reg tx,
    output busy
);
// clock 100MHz
// 434 clock cyles.
// Required Parameters for the state machine is defined below
parameter   idle = 3'b000, state_start = 3'b001,
            tx_msg = 3'b010,
            stop = 3'b100;

// declaring registers
localparam WIDTH = $clog2(CLKS_PER_BIT);

reg [WIDTH-1:0] counter;
reg [2:0] present, index;
reg [7:0] reg_temp;

assign busy = (present !=idle);

always @(posedge clk or posedge reset) begin
	if(reset) begin
		counter <= 0;
		present <= idle;
		index <= 0;
		tx <= 1;
	end else begin
        counter <= counter + 1'b1;
        case (present)
            // idle state.
            idle: begin
                if(start == 1'b1) begin
                     reg_temp <= data;
			present <= state_start;
                     tx <= 1'b0;
                end else begin
                    present <= idle;
                    tx <= 1'b1;
                    counter <= 0;
                end
            end

            // Sending Start Bit
            state_start: begin
                if (counter < CLKS_PER_BIT) tx <= 1'b0;
                else begin
                    counter <= 0; present <= tx_msg; 
	      end
                end

            // send message
            tx_msg: begin
                if (counter < CLKS_PER_BIT) tx <= reg_temp[index];
                else if(index < 8) begin
                    counter <= 0;
                    if (index != 7) index <= index + 1'b1;
                    else begin
                        counter <= 0;
                        index <= 0;
                        present <= stop;
                    end
                end
            end

            // Sending Stop Bit
            stop: begin
                if (counter < CLKS_PER_BIT) tx <= 1'b1;
                else begin
                    counter <= 0;
                    present <= idle;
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

