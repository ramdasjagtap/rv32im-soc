// tb_memread.v - does riscv.v tell the outside when a LOAD is in the memory stage? (step 6d-2)
//
//   make test-memread
//
// The arbiter must know when the CPU needs the bus. MemWrite says it for stores;
// the new output MemRead says it for loads. A tiny program runs on the CPU:
//   addi x1,x0,0x100 | lw x2,0(x1) | add x3,x1,x2 | sw x3,4(x1) | lbu x4,1(x1)
//   beq x0,x0,+8 | lw x5,8(x1) (jumped over) | addi x6,x0,0x104 | lui x7,0x10001 | j .
// So: MemRead = 1 in exactly two clocks (0x100 and 0x101), MemWrite in one (0x104).
`timescale 1ns/1ps

module tb_memread;
  reg clk = 0, reset = 1;
  always #10 clk = ~clk;
  wire [31:0] PC, Instr, ALUResult, WriteData;
  wire MemWrite, MemRead, InstrEn;
  wire [2:0] MemFunct3;

  riscv cpu(.clk(clk), .reset(reset), .PC(PC), .Instr(Instr), .MemWrite(MemWrite), .MemRead(MemRead), .ALUResult(ALUResult),
            .WriteData(WriteData), .ReadData(32'h0000_0007), .MemFunct3(MemFunct3), .irq_timer(1'b0), .irq_ext(1'b0), .InstrEn(InstrEn));
  imem #(.MEM_SIZE(64), .INIT_FILE("")) im(.clk(clk), .we(1'b0), .waddr(32'h0), .wdata(32'h0), .instr_addr(PC), .instr(Instr), .en(InstrEn));

  integer i, n_rd = 0, n_wr = 0, n_both = 0, n_x = 0, pass = 0, fail = 0;
  reg [31:0] a_rd [0:63];
  reg [31:0] a_wr = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask
  always @(negedge clk) if (!reset) begin
    if (MemRead === 1'bx || MemRead === 1'bz) n_x = n_x + 1;
    if (MemRead === 1'b1 && MemWrite === 1'b1) n_both = n_both + 1;
    if (MemRead === 1'b1) begin if (n_rd < 64) a_rd[n_rd] = ALUResult; n_rd = n_rd + 1; end
    if (MemWrite === 1'b1) begin a_wr = ALUResult; n_wr = n_wr + 1; end
  end

  initial begin
    #1;
    for (i = 0; i < 64; i = i + 1) begin im.instr_ram[i] = 32'h0000_0013; a_rd[i] = 32'hFFFF_FFFF; end
    im.instr_ram[0] = 32'h1000_0093; im.instr_ram[1] = 32'h0000_A103; im.instr_ram[2] = 32'h0020_81B3;
    im.instr_ram[3] = 32'h0030_A223; im.instr_ram[4] = 32'h0010_C203; im.instr_ram[5] = 32'h0000_0463;
    im.instr_ram[6] = 32'h0080_A283; im.instr_ram[7] = 32'h1040_0313; im.instr_ram[8] = 32'h1000_13B7; im.instr_ram[9] = 32'h0000_006F;
    repeat (3) @(posedge clk); #2 reset = 0;
    repeat (60) @(posedge clk);
    check(n_x == 0, "MemRead is always 0 or 1 (never x or z: is it assigned?)");
    check(n_rd == 2, "MemRead is 1 in exactly two clocks: one per load (not for add, sw, beq, lui or the load that was jumped over)");
    if (n_rd != 2) $display("      it was 1 in %0d clocks", n_rd);
    check(a_rd[0] === 32'h100 && a_rd[1] === 32'h101, "and in those clocks ALUResult is the load's address (memory stage, M)");
    if (a_rd[0] !== 32'h100 || a_rd[1] !== 32'h101) $display("      addresses %h and %h, want 00000100 and 00000101", a_rd[0], a_rd[1]);
    check(n_both == 0 && n_wr == 1 && a_wr === 32'h104, "MemWrite is as before: one store, never together with MemRead");
    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
