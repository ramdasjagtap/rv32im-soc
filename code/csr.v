// Control and Status Register File
module csr (
    input             clk,
    reset,
    input             CsrE,
    input      [ 2:0] funct3E,
    input      [11:0] addr,
    input      [ 4:0] Rs1E,
    input      [31:0] SrcAE,
    output reg [31:0] rdata
);

    reg  [31:0] mscratch;
    reg  [31:0] wdata;
    wire [31:0] src;
    wire        we;

    always @(*) begin
        case (addr)
            12'h340: rdata = mscratch;  // old value 
            default: rdata = 32'b0;
        endcase
    end

    assign src = funct3E[2] ? {{27{1'b0}}, Rs1E} : SrcAE;

    always @(*) begin
        case (funct3E[1:0])
            2'b01:   wdata = src;
            2'b10:   wdata = rdata | src;
            2'b11:   wdata = rdata & (~src);
            default: wdata = rdata;
        endcase
    end


    assign we = CsrE & ((Rs1E != 0) | (funct3E[1:0] == 2'b01));

    always @(posedge clk or posedge reset) begin
        if (reset) mscratch <= 32'b0;
        else if (we && addr == 12'h340) mscratch <= wdata;
    end

endmodule
