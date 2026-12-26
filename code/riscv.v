// riscvsingle.v - Single-Cycle RISC-V Processor Core
module riscv (
    input  wire        clk,
    input  wire        reset,
    output wire [31:0] PC,
    input  wire [31:0] Instr,
    output wire        MemWrite,
    output wire [31:0] ALUResult,
    output wire [31:0] WriteData,
    input  wire [31:0] ReadData,
    output wire [ 2:0] MemFunct3,
    input  wire        irq_timer,
    input  wire        irq_ext,
    output wire        InstrEn,
    output wire        MemRead
);

    wire CsrD, CsrE;
    wire [4:0] Rs1D, Rs2D, RdE;
    wire StallF, StallD, FlushE, FlushD;
    wire       RegWriteW;
    wire [2:0] ResultSrcW;
    wire RegWriteM, MemWriteM;
    wire [2:0] ResultSrcM, funct3M;
    wire Zero, PCSrc;
    wire [2:0] ResultSrcD, ResultSrcE, funct3E;
    wire [2:0] ImmSrc;
    wire [3:0] ALUControlD, ALUControlE;
    wire [31:0] InstrD;
    wire JalrD, ALUSrcD, RegWriteD, JumpD, MemWriteD, BranchD;
    wire JalrE, ALUSrcE, RegWriteE, JumpE, MemWriteE, BranchE;
    wire [4:0] Rs1E, Rs2E, RdM, RdW;
    wire [1:0] ForwardAE, ForwardBE;
    wire MulDivD, MulDivE;
    wire DivE, DivDone, StallE, FlushM;
    wire ValidD, ValidE, ValidM, ValidW;
    wire EcallD, EcallE;
    wire TrapE;
    wire MretD, MretE, MretGoE;
    wire EbreakE, EbreakD;
    wire IllegalD, IllegalE;

    assign InstrEn   = ~StallD;
    assign EbreakD   = (InstrD == 32'h00100073);
    assign MretD     = (InstrD == 32'h30200073);
    assign EcallD    = (InstrD == 32'h00000073);
    assign MemFunct3 = funct3M;
    assign MemWrite  = MemWriteM;
    assign MemRead   = (ResultSrcM == 3'b001);

    flopenrc #(1) regD_valid (
        .clk(clk),
        .reset(reset),
        .en(~StallD),
        .clear(FlushD),
        .d(1'b1),
        .q(ValidD)
    );

    hazard hu (
        .Rs1E(Rs1E),
        .Rs2E(Rs2E),
        .RdM(RdM),
        .RdW(RdW),
        .RegWriteM(RegWriteM),
        .RegWriteW(RegWriteW),
        .ForwardAE(ForwardAE),
        .ForwardBE(ForwardBE),
        .Rs1D(Rs1D),
        .Rs2D(Rs2D),
        .RdE(RdE),
        .ResultSrcE(ResultSrcE),
        .StallF(StallF),
        .StallD(StallD),
        .FlushE(FlushE),
        .FlushD(FlushD),
        .PCSrcE(PCSrc),
        .DivE(DivE),
        .DivDone(DivDone),
        .StallE(StallE),
        .FlushM(FlushM),
        .TrapE(TrapE),
        .MretGoE(MretGoE)
    );

    // EX/MEM register (control side)
    floprc #(9) regM_ctrl (
        .clk(clk),
        .reset(reset),
        .clear(FlushM),
        .d({RegWriteE, ResultSrcE, MemWriteE, funct3E, ValidE}),
        .q({RegWriteM, ResultSrcM, MemWriteM, funct3M, ValidM})
    );

    //MEM/WB register (control side)
    flopr #(5) regW_ctrl (
        .clk(clk),
        .reset(reset),
        .d({RegWriteM, ResultSrcM, ValidM}),
        .q({RegWriteW, ResultSrcW, ValidW})
    );

    // --- Controller (Brain) ---
    controller c (
        .op(InstrD[6:0]),
        .funct3(InstrD[14:12]),
        .funct7b5(InstrD[30]),
        .ResultSrc(ResultSrcD),
        .MemWrite(MemWriteD),
        .Branch(BranchD),
        .ALUSrc(ALUSrcD),
        .RegWrite(RegWriteD),
        .Jump(JumpD),
        .ImmSrc(ImmSrc),
        .ALUControl(ALUControlD),
        .Jalr(JalrD),
        .funct7(InstrD[31:25]),
        .MulDiv(MulDivD),
        .Csr(CsrD),
        .Illegal(IllegalD)
    );

    //ID/EX pipeline register (control side)
    flopenrc #(23) regE_ctrl (
        .clk(clk),
        .reset(reset),
        .en(~StallE),
        .clear(FlushE),
        .d({
            RegWriteD,
            ResultSrcD,
            MemWriteD,
            ALUSrcD,
            ALUControlD,
            BranchD,
            JumpD,
            JalrD,
            InstrD[14:12],
            MulDivD,
            CsrD,
            ValidD,
            EcallD,
            MretD,
            EbreakD,
            IllegalD
        }),
        .q({
            RegWriteE,
            ResultSrcE,
            MemWriteE,
            ALUSrcE,
            ALUControlE,
            BranchE,
            JumpE,
            JalrE,
            funct3E,
            MulDivE,
            CsrE,
            ValidE,
            EcallE,
            MretE,
            EbreakE,
            IllegalE
        })
    );


    branchunit bu (
        .funct3(funct3E),
        .zero  (Zero),
        .Branch(BranchE),
        .Jump  (JumpE),
        .PCSrc (PCSrc)
    );

    // --- Datapath (Muscles & Plumbing) ---
    datapath dp (
        .clk(clk),
        .reset(reset),
        .ResultSrcM(ResultSrcM),
        .ResultSrc(ResultSrcW),
        .PCSrc(PCSrc),
        .ALUSrc(ALUSrcE),
        .RegWrite(RegWriteW),
        .ImmSrc(ImmSrc),
        .ALUControl(ALUControlE),
        .Zero(Zero),
        .PC(PC),
        .Instr(Instr),
        .ALUResult(ALUResult),
        .WriteData(WriteData),
        .ReadData(ReadData),
        .Jalr(JalrE),
        .InstrD(InstrD),
        .ForwardAE(ForwardAE),
        .ForwardBE(ForwardBE),
        .Rs1E(Rs1E),
        .Rs2E(Rs2E),
        .RdM(RdM),
        .RdW(RdW),
        .Rs1D(Rs1D),
        .Rs2D(Rs2D),
        .RdE(RdE),
        .StallF(StallF),
        .StallD(StallD),
        .FlushE(FlushE),
        .FlushD(FlushD),
        .MulDivE(MulDivE),
        .funct3E(funct3E),
        .StallE(StallE),
        .FlushM(FlushM),
        .DivE(DivE),
        .DivDone(DivDone),
        .CsrE(CsrE),
        .ValidW(ValidW),
        .ValidE(ValidE),
        .IllegalE(IllegalE),
        .TrapE(TrapE),
        .EcallE(EcallE),
        .MretE(MretE),
        .MretGoE(MretGoE),
        .EbreakE(EbreakE),
        .irq_timer(irq_timer),
        .irq_ext(irq_ext),
        .ValidD(ValidD)
    );

endmodule
