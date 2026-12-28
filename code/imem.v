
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
    output reg [DATA_WIDTH-1:0] instr,
    output reg [DATA_WIDTH-1:0] data_word,
    input      [           2:0] funct3
);

    localparam AW = $clog2(MEM_SIZE);
    wire [           1:0] offset = waddr[1:0];
    reg  [           3:0] byte_en;

    reg  [          31:0] word;
    reg  [           2:0] funct3_w;
    reg  [           1:0] offset_w;

    (* ram_style = "block" *)
    reg  [DATA_WIDTH-1:0] instr_ram           [0:MEM_SIZE-1];

    initial begin
        $readmemh(INIT_FILE, instr_ram);
    end

    //   assign instr = instr_ram[instr_addr[31:2]];

    always @(posedge clk) begin
        if (en) instr <= instr_ram[instr_addr[AW+1:2]];
    end

    wire [31:0] shifted = word >> (8 * offset_w);
    wire [31:0] wdata_shifted = wdata << (8 * offset);

    always @(*) begin
        case (funct3)
            3'b000:  byte_en = 4'b0001 << offset;
            3'b001:  byte_en = 4'b0011 << offset;
            default: byte_en = 4'b1111;
        endcase
    end

    always @(posedge clk) begin
        word     <= instr_ram[waddr[AW+1:2]];
        funct3_w <= funct3;
        offset_w <= offset;
        if (we & byte_en[0]) instr_ram[waddr[AW+1:2]][7:0] <= wdata_shifted[7:0];
        if (we & byte_en[1]) instr_ram[waddr[AW+1:2]][15:8] <= wdata_shifted[15:8];
        if (we & byte_en[2]) instr_ram[waddr[AW+1:2]][23:16] <= wdata_shifted[23:16];
        if (we & byte_en[3]) instr_ram[waddr[AW+1:2]][31:24] <= wdata_shifted[31:24];
    end


    always @(*) begin
        case (funct3_w)
            3'b000:  data_word = {{24{shifted[7]}}, shifted[7:0]};
            3'b100:  data_word = {24'h0, shifted[7:0]};
            3'b001:  data_word = {{16{shifted[15]}}, shifted[15:0]};
            3'b101:  data_word = {16'h0, shifted[15:0]};
            default: data_word = word;
        endcase
    end

endmodule
