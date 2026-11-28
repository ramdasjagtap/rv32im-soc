// Control and Status Register File
module csr (
    input             clk,
    reset,
    input             CsrE,
    input      [ 2:0] funct3E,
    input      [11:0] addr,
    input      [ 4:0] Rs1E,
    input      [31:0] SrcAE,
    output reg [31:0] rdata,
    input             ValidW
);

    reg  [31:0] mscratch;
    reg  [31:0] wdata;
    wire [31:0] src;
    wire        we;
    reg  [63:0] mcycle;
    reg  [63:0] minstret;

    always @(*) begin
        case (addr)
            12'hB00, 12'hC00: rdata = mcycle[31:0];
            12'hB80, 12'hC80: rdata = mcycle[63:32];
            12'h340: rdata = mscratch;
            12'hB02, 12'hC02: rdata = minstret[31:0];
            12'hB82, 12'hC82: rdata = minstret[63:32];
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


    always @(posedge clk or posedge reset) begin
        if (reset) minstret <= 64'b0;
        else if (we && addr == 12'hB02) minstret <= wdata;
        else if (we && addr == 12'hB82) minstret <= wdata;
        else if (ValidW) minstret <= minstret + 1'b1;
    end

endmodule
