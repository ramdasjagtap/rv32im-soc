module uart_rx #(parameter CLKS_PER_BIT = 868) (
input clk,
input reset,
input rx,
output reg [7:0] data,
output reg valid
);

reg rx_s, rx_s0;

// synchroniser.
always @(posedge clk or posedge reset) begin
	if(reset) begin
	rx_s <= 1'b1;
	rx_s0 <= 1'b1;
	end else begin
	rx_s0 <= rx;
	rx_s <= rx_s0;
	end
end


reg [7:0] reg_temp;
localparam WIDTH = $clog2(CLKS_PER_BIT);
reg [WIDTH-1:0] counter;
reg [2:0] present;
reg [3:0] index;

localparam idle = 2'b00, start = 2'b01,
		busy = 2'b10, stop = 2'b11;

//rx logic
always @(posedge clk or posedge reset) begin
if(reset) begin
counter <= 0;
reg_temp <= 0;
present <= idle;
index <= 0;
valid <= 0;
data <= 0;
end else begin

case(present)
idle : begin
	index <= 0;
	valid <= 0;
	if(rx_s == 1'b0) begin
	present <= start;
	end else begin
	present <= idle;
	end
end 

start : begin
if(counter == CLKS_PER_BIT/2-1) begin
counter <= 0;
if(rx_s == 1'b0) begin present <= busy; end
else begin present <= idle; end
end else begin
counter <= counter + 1;
present <= start;
end
end

busy : begin
reg_temp[index] <= rx_s;
if(counter == CLKS_PER_BIT -1) begin
counter <= 0;
if(index == 7) begin index <= 0; present <= stop; end
else begin index <= index + 1; end
end else begin
counter <= counter + 1;
end
end

stop : begin
if(counter == CLKS_PER_BIT - 1) begin
counter <= 0;
present <= idle;
if(rx_s == 1'b1) begin data <= reg_temp; valid <= 1'b1; end
else begin valid <= 1'b0; end
end else begin
counter <= counter + 1;
end
end

default: begin
 valid <= 0;
 reg_temp <= 0;
end

endcase
end
end

endmodule
