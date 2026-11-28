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
    reg  [63:0] mcycle;
    wire [31:0] mcyclel, mcycleh;
    wire [31:0] cycle, cycleh;

    always @(*) begin
        case (addr)
            12'hB00, 12'hC00: rdata = mcycle[31:0];
            12'hB80, 12'hC80: rdata = mcycle[63:32];
            12'h340: rdata = mscratch;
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

    always @(posedge clk or posedge reset) begin
        if (reset) mcycle <= 64'b0;
        else if (we && addr == 12'hB00) mcycle[31:0] <= wdata;
        else if (we && addr == 12'hB80) mcycle[63:32] <= wdata;
        else mcycle <= mcycle + 1'b1;
    end

endmodule
