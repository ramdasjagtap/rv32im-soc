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
    input             ValidW,
    input             EcallE,
    input      [31:0] PCE,
    output            TrapE,
    output     [31:0] mtvec_o,
    output            MretGoE,
    output     [31:0] mepc_o,
    input             MretE,
    input             EbreakE,
    input             ValidE,
    input             IllegalE,
    input             irq_timer,
    input             DivE,
    input             irq_ext,
    input             MisalignedE
);

    reg  [31:0] mscratch;
    reg  [31:0] wdata;
    wire [31:0] src;
    wire        we;
    reg  [63:0] mcycle;
    reg  [63:0] minstret;
    reg         known;
    reg [31:0] mtvec, mepc, mcause;
    reg mstatus_mie, mstatus_mpie;
    wire wants_write;
    wire ro;
    wire BadCsrE;
    reg  mie_mtie;
    wire exc, irq;
    wire ext_pend, timer_pend;
    reg        mie_meie;
    reg [31:0] pmpaddr0;


    assign ext_pend    = mie_meie & irq_ext;
    assign timer_pend  = mie_mtie & irq_timer;
    assign exc         = ValidE & (EcallE | EbreakE | IllegalE | BadCsrE | MisalignedE);
    assign irq         = ValidE & mstatus_mie & (ext_pend | timer_pend) & (~DivE);
    assign TrapE       = exc | irq;
    assign BadCsrE     = CsrE & (~known | (ro & wants_write));
    assign ro          = (addr[11:10] == 2'b11);
    assign MretGoE     = MretE & (~TrapE);
    assign mepc_o      = mepc;
    assign mtvec_o     = mtvec;
    assign src         = funct3E[2] ? {{27{1'b0}}, Rs1E} : SrcAE;
    assign we          = CsrE & (~TrapE) & wants_write;
    assign wants_write = (funct3E[1:0] == 2'b01) | (Rs1E != 0);

    always @(*) begin
        known = 1'b1;
        case (addr)
            12'hB00, 12'hC00: rdata = mcycle[31:0];
            12'hB80, 12'hC80: rdata = mcycle[63:32];
            12'h340: rdata = mscratch;
            12'hB02, 12'hC02: rdata = minstret[31:0];
            12'hB82, 12'hC82: rdata = minstret[63:32];
            12'h300: rdata = {24'b0, mstatus_mpie, 3'b0, mstatus_mie, 3'b0};
            12'h305: rdata = mtvec;
            12'h341: rdata = mepc;
            12'h342: rdata = mcause;
            12'h343: rdata = 32'b0;
            12'h301: rdata = (1 << 30) | (1 << 12) | (1 << 8);
            12'hF11, 12'hF12, 12'hF13, 12'hF14: rdata = 32'b0;
            12'h7A0, 12'h7A1, 12'h7A2: rdata = 32'h0;
            12'h3A0: rdata = 32'h0;
            12'h3B0: rdata = pmpaddr0;
            12'h304: rdata = {20'b0, mie_meie, 3'b0, mie_mtie, 7'b0};
            12'h344: rdata = {20'b0, irq_ext, 3'b0, irq_timer, 7'b0};
            default: begin
                rdata = 32'b0;
                known = 0;
            end
        endcase
    end

    always @(*) begin
        case (funct3E[1:0])
            2'b01:   wdata = src;
            2'b10:   wdata = rdata | src;
            2'b11:   wdata = rdata & (~src);
            default: wdata = rdata;
        endcase
    end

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
        if (reset) pmpaddr0 <= 32'h0;
        else if (we && addr == 12'h3B0) pmpaddr0 <= wdata;
    end

    always @(posedge clk or posedge reset) begin
        if (reset) minstret <= 64'b0;
        else if (we && addr == 12'hB02) minstret[31:0] <= wdata;
        else if (we && addr == 12'hB82) minstret[63:32] <= wdata;
        else if (ValidW) minstret <= minstret + 1'b1;
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            mtvec        <= 0;
            mepc         <= 0;
            mcause       <= 0;
            mstatus_mpie <= 0;
            mstatus_mie  <= 0;
            mie_mtie     <= 0;
            mie_meie     <= 0;
        end else if (TrapE) begin
            mepc <= PCE;
            mcause <= irq ? (ext_pend ? 32'h8000_000B: 32'h8000_0007 ): (IllegalE | BadCsrE) ? 32'h2 : EbreakE ? 32'h3 : MisalignedE ? 32'h0:32'hB;
            mstatus_mpie <= mstatus_mie;
            mstatus_mie <= 1'b0;
        end else if (MretGoE) begin
            mstatus_mie  <= mstatus_mpie;
            mstatus_mpie <= 1'b1;
        end else if (we) begin
            case (addr)
                12'h300: begin
                    mstatus_mpie <= wdata[7];
                    mstatus_mie  <= wdata[3];
                end
                12'h305: mtvec <= wdata;
                12'h341: mepc <= wdata;
                12'h342: mcause <= wdata;
                12'h304: begin
                    mie_mtie <= wdata[7];
                    mie_meie <= wdata[11];
                end
            endcase
        end
    end

endmodule
