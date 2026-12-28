module dmem_lane #(
    parameter MEM_SIZE  = 4096,
    parameter INIT_FILE = ""
) (
    input                             clk,
    input                             we,
    input      [$clog2(MEM_SIZE)-1:0] row,
    input      [                 7:0] wdata,
    output reg [                 7:0] rdata,
    input                             b_we,
    input      [$clog2(MEM_SIZE)-1:0] b_row,
    input      [                 7:0] b_wdata,
    output reg [                 7:0] b_rdata
);

    (* ram_style = "block" *)
    reg [7:0] ram[0:MEM_SIZE-1];

    initial begin
        if (INIT_FILE != "") $readmemh(INIT_FILE, ram);
    end

    always @(posedge clk) begin
        rdata <= ram[row];
        if (we) ram[row] <= wdata;
    end

    always @(posedge clk) begin
        b_rdata <= ram[b_row];
        if (b_we) ram[b_row] <= b_wdata;
    end

endmodule
