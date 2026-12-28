module dmem #(
    parameter ADDR_WIDTH = 32,
    DATA_WIDTH = 32,
    MEM_SIZE = 4096,
    INIT_FILE = ""
) (
    input                       clk,
    input                       wr_en,
    input      [           2:0] funct3,
    input      [ADDR_WIDTH-1:0] addr,
    input      [DATA_WIDTH-1:0] wr_data,
    output reg [DATA_WIDTH-1:0] rd_data,
    input                       b_we,
    input      [          31:0] b_addr,
    input      [           7:0] b_wdata,
    output     [          31:0] b_word
);


    // address decoder
    localparam AW = $clog2(MEM_SIZE);
    //which row 
    wire [AW-1:0] word_addr = addr[AW+1:2];
    // which bytes inside the row.
    wire [   1:0] offset = addr[1:0];

    wire [AW-1:0] next_row = word_addr + 1'b1;
    wire [AW-1:0] row0 = (offset > 0) ? next_row : word_addr;
    wire [AW-1:0] row1 = (offset > 1) ? next_row : word_addr;
    wire [AW-1:0] row2 = (offset > 2) ? next_row : word_addr;
    wire [AW-1:0] row3 = word_addr;

    /* funct3 
* 000 -> byte, 001 -> half, 
* 010 -> word, 100 -> byte unsigned
* 101 -> half unsigned
* */
    wire [  31:0] word;
    reg  [   2:0] funct3_w;
    reg  [   1:0] offset_w;
    reg  [   3:0] size_en;
    always @(posedge clk) begin
        funct3_w <= funct3;
        offset_w <= offset;
    end

    wire [31:0] shifted = {word, word} >> (8 * offset_w);

    always @(*) begin
        case (funct3_w)
            // lb   
            3'b000:  rd_data = {{24{shifted[7]}}, shifted[7:0]};
            // lbu
            3'b100:  rd_data = {24'b0, shifted[7:0]};
            // lh
            3'b001:  rd_data = {{16{shifted[15]}}, shifted[15:0]};
            //lbu
            3'b101:  rd_data = {16'b0, shifted[15:0]};
            // lw 
            3'b010:  rd_data = shifted;
            default: rd_data = shifted;
        endcase
    end

    // Port B 
    wire [AW-1:0] b_row = b_addr[AW+1:2];
    always @(*) begin
        case (funct3)
            3'b000:  size_en = 4'b0001;
            3'b001:  size_en = 4'b0011;
            default: size_en = 4'b1111;
        endcase
    end

    wire [ 7:0] en_twice = {size_en, size_en} << offset;
    wire [63:0] wd_twice = {wr_data, wr_data} << (8 * offset);

    wire [ 3:0] byte_en = en_twice[7:4];
    wire [31:0] wdata_shifted = wd_twice[63:32];

    dmem_lane #(
        .MEM_SIZE (MEM_SIZE),
        .INIT_FILE((INIT_FILE == "") ? "" : {INIT_FILE, ".0"})
    ) lane0 (
        .clk(clk),
        .we(wr_en & byte_en[0]),
        .row(row0),
        .wdata(wdata_shifted[7:0]),
        .rdata(word[7:0]),
        .b_we(b_we & (b_addr[1:0] == 2'd0)),
        .b_row(b_row),
        .b_wdata(b_wdata),
        .b_rdata(b_word[7:0])
    );


    dmem_lane #(
        .MEM_SIZE (MEM_SIZE),
        .INIT_FILE((INIT_FILE == "") ? "" : {INIT_FILE, ".1"})
    ) lane1 (
        .clk(clk),
        .we(wr_en & byte_en[1]),
        .row(row1),
        .wdata(wdata_shifted[15:8]),
        .rdata(word[15:8]),
        .b_we(b_we & (b_addr[1:0] == 2'd1)),
        .b_row(b_row),
        .b_wdata(b_wdata),
        .b_rdata(b_word[15:8])
    );


    dmem_lane #(
        .MEM_SIZE (MEM_SIZE),
        .INIT_FILE((INIT_FILE == "") ? "" : {INIT_FILE, ".2"})
    ) lane2 (
        .clk(clk),
        .we(wr_en & byte_en[2]),
        .row(row2),
        .wdata(wdata_shifted[23:16]),
        .rdata(word[23:16]),
        .b_we(b_we & (b_addr[1:0] == 2'd2)),
        .b_row(b_row),
        .b_wdata(b_wdata),
        .b_rdata(b_word[23:16])
    );

    dmem_lane #(
        .MEM_SIZE (MEM_SIZE),
        .INIT_FILE((INIT_FILE == "") ? "" : {INIT_FILE, ".3"})
    ) lane3 (
        .clk(clk),
        .we(wr_en & byte_en[3]),
        .row(row3),
        .wdata(wdata_shifted[31:24]),
        .rdata(word[31:24]),
        .b_we(b_we & (b_addr[1:0] == 2'd3)),
        .b_row(b_row),
        .b_wdata(b_wdata),
        .b_rdata(b_word[31:24])
    );



endmodule
