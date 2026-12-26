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
    output reg [          31:0] b_word
);

    // data memory array.
    (* ram_style = "block" *)
    reg [DATA_WIDTH-1:0] dmem_arr[0:MEM_SIZE-1];

    // address decoder
    localparam AW = $clog2(MEM_SIZE);
    //which row 
    wire [AW-1:0] word_addr = addr[AW+1:2];
    // which bytes inside the row.
    wire [   1:0] offset = addr[1:0];

    /* funct3 
* 000 -> byte, 001 -> half, 
* 010 -> word, 100 -> byte unsigned
* 101 -> half unsigned
* */
    initial begin
        if (INIT_FILE != "") $readmemh(INIT_FILE, dmem_arr);
    end

    reg [31:0] word;
    reg [ 2:0] funct3_w;
    reg [ 1:0] offset_w;

    always @(posedge clk) begin
        word     <= dmem_arr[word_addr];
        funct3_w <= funct3;
        offset_w <= offset;
    end

    wire [31:0] shifted = word >> (8 * offset_w);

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
            3'b010:  rd_data = word;
            default: rd_data = word;
        endcase
    end

    reg [3:0] byte_en;
    always @(*) begin
        case (funct3)
            3'b000:  byte_en = 4'b0001 << offset;  // sb
            3'b001:  byte_en = 4'b0011 << offset;  // sh 
            default: byte_en = 4'b1111;  // sw
        endcase
    end

    wire [DATA_WIDTH-1:0] wdata_shifted = wr_data << (8 * offset);

    always @(posedge clk) begin
        if (wr_en) begin
            if (byte_en[0]) dmem_arr[word_addr][7:0] <= wdata_shifted[7:0];
            if (byte_en[1]) dmem_arr[word_addr][15:8] <= wdata_shifted[15:8];
            if (byte_en[2]) dmem_arr[word_addr][23:16] <= wdata_shifted[23:16];
            if (byte_en[3]) dmem_arr[word_addr][31:24] <= wdata_shifted[31:24];
        end
    end

    // Port B 
    wire [AW-1:0] b_row = b_addr[AW+1:2];

    always @(posedge clk) begin
        b_word <= dmem_arr[b_row];
        if (b_we) begin
            case (b_addr[1:0])
                2'b00: dmem_arr[b_row][7:0] <= b_wdata;
                2'b01: dmem_arr[b_row][15:8] <= b_wdata;
                2'b10: dmem_arr[b_row][23:16] <= b_wdata;
                2'b11: dmem_arr[b_row][31:24] <= b_wdata;
            endcase
        end
    end

endmodule
