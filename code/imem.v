
module imem #(
    parameter DATA_WIDTH = 32,
    ADDR_WIDTH = 32,
    MEM_SIZE = 512,
    INIT_FILE = "rv32i_test.hex"
) (
    input                       clk,
    input                       we,
    input                       en,
    input      [ADDR_WIDTH-1:0] waddr,
    input      [DATA_WIDTH-1:0] wdata,
    input      [ADDR_WIDTH-1:0] instr_addr,
    output reg [DATA_WIDTH-1:0] instr
);

    localparam AW = $clog2(MEM_SIZE);

    (* ram_style = "block" *)
    reg [DATA_WIDTH-1:0] instr_ram[0:MEM_SIZE-1];

    initial begin
        $readmemh(INIT_FILE, instr_ram);
    end

    //   assign instr = instr_ram[instr_addr[31:2]];

    always @(posedge clk) begin
        if (en) instr <= instr_ram[instr_addr[AW+1:2]];
    end

    always @(posedge clk) begin
        if (we) instr_ram[waddr[AW+1:2]] <= wdata;
    end

endmodule
