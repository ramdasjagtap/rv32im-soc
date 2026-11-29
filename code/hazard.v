// Hazard module for pipelined cpu
module hazard (
    input  wire [4:0] Rs1E,
    Rs2E,
    input  wire [4:0] RdM,
    RdW,
    input  wire       RegWriteM,
    RegWriteW,
    output reg  [1:0] ForwardAE,
    ForwardBE,
    input  wire [4:0] Rs1D,
    Rs2D,
    RdE,
    input  wire [2:0] ResultSrcE,
    output wire       StallF,
    StallD,
    FlushE,
    input  wire       PCSrcE,
    output wire       FlushD,
    input  wire       DivE,
    DivDone,
    output wire       StallE,
    FlushM,
    input  wire       TrapE,
    input  wire       MretGoE
);


    always @(*) begin

        if ((Rs1E == RdM) & RegWriteM & (Rs1E != 0)) begin
            ForwardAE = 2'b10;
        end else if ((Rs1E == RdW) & RegWriteW & (Rs1E != 0)) begin
            ForwardAE = 2'b01;
        end else begin
            ForwardAE = 2'b00;
        end

        if ((Rs2E == RdM) & RegWriteM & (Rs2E != 0)) begin
            ForwardBE = 2'b10;
        end else if ((Rs2E == RdW) & RegWriteW & (Rs2E != 0)) begin
            ForwardBE = 2'b01;
        end else begin
            ForwardBE = 2'b00;
        end

    end

    wire lwStall;
    wire divStall;
    assign lwStall  = (ResultSrcE == 3'b001) && ((Rs1D == RdE) || (Rs2D == RdE));

    assign FlushE   = lwStall | PCSrcE | TrapE | MretGoE;
    assign FlushD   = PCSrcE | TrapE | MretGoE;
    assign FlushM   = divStall | TrapE;

    assign divStall = DivE & ~DivDone;
    assign StallF   = (lwStall | divStall) & ~(TrapE | MretGoE);
    assign StallD   = (lwStall | divStall) & ~(TrapE | MretGoE);
    assign StallE   = divStall;

endmodule
