// datapath.v - Single-Cycle RISC-V Datapath
module datapath (
    input  wire        clk,
    input  wire        reset,
    input  wire [ 2:0] ResultSrc,
    input  wire        PCSrc,
    input  wire        ALUSrc,
    input  wire        RegWrite,
    input  wire [ 2:0] ImmSrc,
    input  wire [ 3:0] ALUControl,
    output wire        Zero,
    output wire [31:0] PC,
    input  wire [31:0] Instr,
    output wire [31:0] ALUResult,
    output wire [31:0] WriteData,
    input  wire [31:0] ReadData,
    input  wire        Jalr,
    output wire [31:0] InstrD,
    input  wire [ 1:0] ForwardAE,
    ForwardBE,
    output wire [ 4:0] Rs1E,
    Rs2E,
    RdM,
    RdW,
    input  wire [ 2:0] ResultSrcM,
    input  wire        StallF,
    StallD,
    FlushE,
    FlushD,
    output wire [ 4:0] Rs1D,
    Rs2D,
    RdE,
    input  wire        MulDivE,
    input  wire [ 2:0] funct3E,
    input  wire        StallE,
    FlushM,
    output wire        DivE,
    DivDone,
    input  wire        CsrE,
    input  wire        ValidW,
    output wire        TrapE,
    input  wire        EcallE,
    input  wire        MretE,
    output wire        MretGoE,
    input  wire        EbreakE,
    input  wire        ValidE,
    input  wire        IllegalE,
    input  wire        irq_timer,
    input  wire        irq_ext,
    input  wire        ValidD
);

    wire [31:0] ALUResultW, ReadDataW, PCPlus4W, ImmExtW, PCTargetW;
    wire [31:0] PCNext, PCPlus4, PCTarget;
    wire [31:0] ALUResultE, RD2E, PCPlus4M, ImmExtM, PCTargetM;
    wire [31:0] ImmExt;
    wire [31:0] SrcA, SrcB;
    wire [31:0] Result;
    wire [31:0] PCBranch;
    wire [31:0] PCD, PCPlus4D;
    wire [31:0] RD1D, RD2D;
    wire [31:0] ImmExtE, PCE, PCPlus4E;
    wire [31:0] RD1E, WriteDataE;
    wire [31:0] MdResultE;
    wire [31:0] ExResultE;
    wire [31:0] CsrRdataE;
    wire [31:0] MtvecE;
    wire [31:0] MepcE;
    wire [31:0] JumpTargetE;
    wire        MisalignedE;

    assign JumpTargetE = Jalr ? {ALUResultE[31:1], 1'b0} : PCTarget;
    assign MisalignedE = PCSrc & JumpTargetE[1];

    assign Rs1D        = InstrD[19:15];
    assign Rs2D        = InstrD[24:20];
    assign InstrD      = ValidD ? Instr : 32'b0;
    // CSR
    csr CSR (
        .clk(clk),
        .reset(reset),
        .CsrE(CsrE),
        .addr(ImmExtE[11:0]),
        .funct3E(funct3E),
        .Rs1E(Rs1E),
        .SrcAE(SrcA),
        .rdata(CsrRdataE),
        .ValidW(ValidW),
        .TrapE(TrapE),
        .EcallE(EcallE),
        .PCE(PCE),
        .mtvec_o(MtvecE),
        .MretE(MretE),
        .MretGoE(MretGoE),
        .mepc_o(MepcE),
        .EbreakE(EbreakE),
        .ValidE(ValidE),
        .IllegalE(IllegalE),
        .irq_timer(irq_timer),
        .DivE(DivE),
        .irq_ext(irq_ext),
        .MisalignedE(MisalignedE)
    );

    // --- Next PC Logic ---
    flopenr #(32) pcreg (
        .clk(clk),
        .reset(reset),
        .en(~StallF),
        .d(PCNext),
        .q(PC)
    );

    adder pcadd4 (
        .a(PC),
        .b(32'd4),
        .y(PCPlus4)
    );

    // IF/ID pipeline register
    flopenrc #(64) regD (
        .clk(clk),
        .reset(reset),
        .en(~StallD),
        .clear(FlushD),
        .d({PC, PCPlus4}),
        .q({PCD, PCPlus4D})
    );

    adder pctargetadd (
        .a(PCE),
        .b(ImmExtE),
        .y(PCTarget)
    );

    mux2 #(32) pcmux (
        .d0(PCPlus4),
        .d1(PCTarget),
        .s (PCSrc),
        .y (PCBranch)
    );

    assign PCNext = TrapE ? MtvecE : MretGoE ? MepcE : Jalr ? {ALUResultE[31:1], 1'b0} : PCBranch;

    // --- Register File & Sign Extension ---
    regfile #(32) rf (
        .clk(clk),
        .wr_en(RegWrite),
        .rd_addr1(InstrD[19:15]),
        .rd_addr2(InstrD[24:20]),
        .wr_addr(RdW),
        .wr_data(Result),
        .rd_data1(RD1D),
        .rd_data2(RD2D)
    );

    extend ext (
        .instr (InstrD[31:7]),
        .immsrc(ImmSrc),
        .immext(ImmExt)
    );

    // ID/EX pipeline register
    flopenrc #(175) regE (
        .clk(clk),
        .reset(reset),
        .en(~StallE),
        .clear(FlushE),
        .d({RD1D, RD2D, ImmExt, PCD, PCPlus4D, InstrD[11:7], InstrD[19:15], InstrD[24:20]}),
        .q({RD1E, RD2E, ImmExtE, PCE, PCPlus4E, RdE, Rs1E, Rs2E})
    );

    wire [31:0] FwdM;
    assign FwdM = (ResultSrcM == 3'b010) ? PCPlus4M : (ResultSrcM == 3'b011) ? ImmExtM : (ResultSrcM == 3'b100) ? PCTargetM : ALUResult;


    // Forwarding muxes 
    mux3 #(32) famux (
        .d0 (RD1E),
        .d1 (Result),
        .d2 (FwdM),
        .sel(ForwardAE),
        .y  (SrcA)
    );

    mux3 #(32) fbmux (
        .d0 (RD2E),
        .d1 (Result),
        .d2 (FwdM),
        .sel(ForwardBE),
        .y  (WriteDataE)
    );


    // --- ALU Execution ---
    mux2 #(32) srcbmux (
        .d0(WriteDataE),
        .d1(ImmExtE),
        .s (ALUSrc),
        .y (SrcB)
    );

    alu alu_inst (
        .a(SrcA),
        .b(SrcB),
        .alucontrol(ALUControl),
        .alu_out(ALUResultE),
        .zero(Zero)
    );

    // mul div
    muldiv mdu (
        .a(SrcA),
        .b(WriteDataE),
        .funct3(funct3E),
        .result(MdResultE)
    );

    wire        DivBusy;
    wire        DivStart = DivE & ~DivBusy & ~DivDone;
    wire [31:0] DivResE;
    assign DivE = MulDivE & funct3E[2];

    // divider 
    divider div (
        .clk(clk),
        .reset(reset),
        .start(DivStart),
        .a(SrcA),
        .b(WriteDataE),
        .op(funct3E[1:0]),
        .busy(DivBusy),
        .done(DivDone),
        .result(DivResE)
    );

    //EX/MEM pipeline register
    floprc #(165) regM (
        .clk(clk),
        .reset(reset),
        .clear(FlushM),
        .d({ExResultE, WriteDataE, PCPlus4E, ImmExtE, PCTarget, RdE}),
        .q({ALUResult, WriteData, PCPlus4M, ImmExtM, PCTargetM, RdM})
    );

    //MEM/WB pipeline register
    flopr #(133) regW (
        .clk(clk),
        .reset(reset),
        .d({ALUResult, PCPlus4M, ImmExtM, PCTargetM, RdM}),
        .q({ALUResultW, PCPlus4W, ImmExtW, PCTargetW, RdW})
    );


    // --- Result Mux ---
    assign Result = (ResultSrc == 3'b000) ? ALUResultW :
                  (ResultSrc == 3'b001) ? ReadDataW  :
                  (ResultSrc == 3'b010) ? PCPlus4W   :
                  (ResultSrc == 3'b011) ? ImmExtW    : 
                  (ResultSrc == 3'b100) ? PCTargetW  : 32'bx;

    assign ExResultE = CsrE ? CsrRdataE : MulDivE ? (funct3E[2] ? DivResE : MdResultE) : ALUResultE;
    assign ReadDataW = ReadData;
endmodule
