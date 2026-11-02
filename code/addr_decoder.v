module addr_decoder(
	input wire [31:0] addr,
	output wire is_ram,
	output wire is_io
);

assign is_ram = (addr[31:14] == 18'h00004);
assign is_io = (addr[31:28] == 4'h1);


endmodule
