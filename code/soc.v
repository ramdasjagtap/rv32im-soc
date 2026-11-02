module soc(
	input wire clk,
	input wire reset,
	output wire io_we,
	output wire [31:0] io_addr,
	output wire [31:0] io_wdata,
	output wire [31:0]io_rdata
);

wire [31:0] Instr, ReadData;
wire [2:0]MemFunct3;
wire [31:0] ram_data;
wire [31:0]PC;
wire [31:0] ALUResult;
wire MemWrite;
wire [31:0] WriteData;
wire is_io,is_ram;

assign ReadData = is_ram ? io_rdata : is_io ? io_wdata : 32'b0;
assign io_wdata = WriteData;
assign io_addr = ALUResult;
assign io_we = MemWrite & is_io;

riscv cpu(
.clk(clk),
.reset(reset),
.PC(PC),
.Instr(Instr),
.MemWrite(MemWrite),
.ALUResult(ALUResult),
.WriteData(WriteData),
.ReadData(ReadData),
.MemFunct3(MemFunct3)
);

imem imem_u(
.instr_addr(PC),
.instr(Instr)
);

dmem dmem_u(
.clk(clk),
.wr_en((is_ram & MemWrite)),
.funct3(MemFunct3),
.addr(ALUResult),
.wr_data(WriteData),
.rd_data(ram_data)
);

addr_decoder dec(
.addr(io_addr),
.is_ram(is_ram),
.is_io(is_io)
);


endmodule
