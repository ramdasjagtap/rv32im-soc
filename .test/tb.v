// tb.v - Self-checking RV32I testbench for the single-cycle RISC-V core
//
// Default mode: unit-tests every RV32I instruction in isolation.
//   Before each case the testbench seeds registers, data memory and the PC
//   directly (hierarchical references), places the instruction under test in
//   instruction memory and clocks the core.  Afterwards the WHOLE architectural
//   state (x1..x31, every dmem word, PC) is compared against the expected
//   state, so a wrong result, a missing write and a stray write all fail.
//   Because each case is seeded independently, a broken instruction cannot
//   cascade into failures of the other instructions.
//   Every instruction is reported as WORKING or FAILING, and the summary gives
//   the number of working RV32I instructions (out of the 37 tested; FENCE,
//   ECALL and EBREAK are not counted).
//
// +run_hex mode: runs the program loaded by imem from rv32i_test.hex until it
//   halts (PC stops changing, e.g. "j ." / jal x0,0) and dumps the registers.
//
// +bench mode: loads a benchmark program (+hex=FILE) into imem, runs it from
//   reset until it halts and measures cycles, instructions retired, CPI/IPC,
//   branch behaviour and the dynamic instruction mix.  The numbers are also
//   written as key=value lines to +stats=FILE for bench/scripts/report.py.
//   +expect_reg=N +expect=HEX checks the result register after the halt.
//
// All output goes to the console and to a log file (default rv32i_results.log).
//
// Plusargs: +run_hex  +verbose (also print passing cases)
//           +vcd (dump tb.vcd)  +cycles=N (max cycles in +run_hex/+bench mode)
//           +log=FILE (log file name)
//           +bench +hex=FILE +name=NAME +stats=FILE +clk_ns=T
//           +expect_reg=N +expect=HEX
module tb;

  // ---------------------------------------------------------------------------
  // DUT: core + instruction memory + data memory
  // ---------------------------------------------------------------------------
  reg         clk;
  reg         reset;
  wire [31:0] PC, Instr, ALUResult, WriteData, ReadData;
  wire        MemWrite;

  riscv dut (
      .clk(clk),
      .reset(reset),
      .PC(PC),
      .Instr(Instr),
      .MemWrite(MemWrite),
      .ALUResult(ALUResult),
      .WriteData(WriteData),
      .ReadData(ReadData)
  );

  imem imem_u (
      .instr_addr(PC),
      .instr(Instr)
  );

  dmem dmem_u (
      .clk(clk),
      .wr_en(MemWrite),
      .funct3(Instr[14:12]),
      .addr(ALUResult),
      .wr_data(WriteData),
      .rd_data(ReadData)
  );

  // ---------------------------------------------------------------------------
  // Constants
  // ---------------------------------------------------------------------------
  localparam [31:0] CASE_PC    = 32'h0000_0100;  // where single instructions run
  localparam        IMEM_WORDS = 512;
  localparam        DMEM_WORDS = 64;
  localparam [31:0] NOP        = 32'h0000_0013;  // addi x0, x0, 0

  localparam [6:0] OP_R     = 7'b0110011;
  localparam [6:0] OP_I     = 7'b0010011;
  localparam [6:0] OP_LOAD  = 7'b0000011;
  localparam [6:0] OP_STORE = 7'b0100011;
  localparam [6:0] OP_BR    = 7'b1100011;
  localparam [6:0] OP_JAL   = 7'b1101111;
  localparam [6:0] OP_JALR  = 7'b1100111;
  localparam [6:0] OP_LUI   = 7'b0110111;
  localparam [6:0] OP_AUIPC = 7'b0010111;
  localparam [6:0] OP_FENCE = 7'b0001111;

  // Data used by the load / store tests
  localparam [31:0] LD_WORD = 32'h80F1_7F82;  // bytes @0x40: 82 7F F1 80
  localparam [31:0] ST_OLD  = 32'h1122_3344;
  localparam [31:0] ST_DATA = 32'hAABB_CCDD;

  // ---------------------------------------------------------------------------
  // Instruction encoders (operands in assembly order)
  // ---------------------------------------------------------------------------
  function [31:0] enc_r(input [6:0] f7, input [2:0] f3, input [4:0] rd,
                        input [4:0] rs1, input [4:0] rs2);
    enc_r = {f7, rs2, rs1, f3, rd, OP_R};
  endfunction

  function [31:0] enc_i(input [6:0] op, input [2:0] f3, input [4:0] rd,
                        input [4:0] rs1, input [31:0] imm);
    enc_i = {imm[11:0], rs1, f3, rd, op};
  endfunction

  function [31:0] enc_s(input [2:0] f3, input [4:0] rs2, input [31:0] imm,
                        input [4:0] rs1);
    enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], OP_STORE};
  endfunction

  function [31:0] enc_b(input [2:0] f3, input [4:0] rs1, input [4:0] rs2,
                        input [31:0] off);
    enc_b = {off[12], off[10:5], rs2, rs1, f3, off[4:1], off[11], OP_BR};
  endfunction

  function [31:0] enc_u(input [6:0] op, input [4:0] rd, input [31:0] imm20);
    enc_u = {imm20[19:0], rd, op};
  endfunction

  // R-type: rd, rs1, rs2
  function [31:0] rv_add (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_add  = enc_r(7'h00, 3'b000, rd, rs1, rs2); endfunction
  function [31:0] rv_sub (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_sub  = enc_r(7'h20, 3'b000, rd, rs1, rs2); endfunction
  function [31:0] rv_sll (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_sll  = enc_r(7'h00, 3'b001, rd, rs1, rs2); endfunction
  function [31:0] rv_slt (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_slt  = enc_r(7'h00, 3'b010, rd, rs1, rs2); endfunction
  function [31:0] rv_sltu(input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_sltu = enc_r(7'h00, 3'b011, rd, rs1, rs2); endfunction
  function [31:0] rv_xor (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_xor  = enc_r(7'h00, 3'b100, rd, rs1, rs2); endfunction
  function [31:0] rv_srl (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_srl  = enc_r(7'h00, 3'b101, rd, rs1, rs2); endfunction
  function [31:0] rv_sra (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_sra  = enc_r(7'h20, 3'b101, rd, rs1, rs2); endfunction
  function [31:0] rv_or  (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_or   = enc_r(7'h00, 3'b110, rd, rs1, rs2); endfunction
  function [31:0] rv_and (input [4:0] rd, input [4:0] rs1, input [4:0] rs2); rv_and  = enc_r(7'h00, 3'b111, rd, rs1, rs2); endfunction

  // I-type ALU: rd, rs1, imm
  function [31:0] rv_addi (input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_addi  = enc_i(OP_I, 3'b000, rd, rs1, imm); endfunction
  function [31:0] rv_slti (input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_slti  = enc_i(OP_I, 3'b010, rd, rs1, imm); endfunction
  function [31:0] rv_sltiu(input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_sltiu = enc_i(OP_I, 3'b011, rd, rs1, imm); endfunction
  function [31:0] rv_xori (input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_xori  = enc_i(OP_I, 3'b100, rd, rs1, imm); endfunction
  function [31:0] rv_ori  (input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_ori   = enc_i(OP_I, 3'b110, rd, rs1, imm); endfunction
  function [31:0] rv_andi (input [4:0] rd, input [4:0] rs1, input [31:0] imm); rv_andi  = enc_i(OP_I, 3'b111, rd, rs1, imm); endfunction
  function [31:0] rv_slli (input [4:0] rd, input [4:0] rs1, input [4:0] sh); rv_slli = enc_i(OP_I, 3'b001, rd, rs1, {7'h00, sh}); endfunction
  function [31:0] rv_srli (input [4:0] rd, input [4:0] rs1, input [4:0] sh); rv_srli = enc_i(OP_I, 3'b101, rd, rs1, {7'h00, sh}); endfunction
  function [31:0] rv_srai (input [4:0] rd, input [4:0] rs1, input [4:0] sh); rv_srai = enc_i(OP_I, 3'b101, rd, rs1, {7'h20, sh}); endfunction

  // Loads: rd, imm(rs1)
  function [31:0] rv_lb (input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_lb  = enc_i(OP_LOAD, 3'b000, rd, rs1, imm); endfunction
  function [31:0] rv_lh (input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_lh  = enc_i(OP_LOAD, 3'b001, rd, rs1, imm); endfunction
  function [31:0] rv_lw (input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_lw  = enc_i(OP_LOAD, 3'b010, rd, rs1, imm); endfunction
  function [31:0] rv_lbu(input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_lbu = enc_i(OP_LOAD, 3'b100, rd, rs1, imm); endfunction
  function [31:0] rv_lhu(input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_lhu = enc_i(OP_LOAD, 3'b101, rd, rs1, imm); endfunction

  // Stores: rs2, imm(rs1)
  function [31:0] rv_sb(input [4:0] rs2, input [31:0] imm, input [4:0] rs1); rv_sb = enc_s(3'b000, rs2, imm, rs1); endfunction
  function [31:0] rv_sh(input [4:0] rs2, input [31:0] imm, input [4:0] rs1); rv_sh = enc_s(3'b001, rs2, imm, rs1); endfunction
  function [31:0] rv_sw(input [4:0] rs2, input [31:0] imm, input [4:0] rs1); rv_sw = enc_s(3'b010, rs2, imm, rs1); endfunction

  // Branches: rs1, rs2, byte offset
  function [31:0] rv_beq (input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_beq  = enc_b(3'b000, rs1, rs2, off); endfunction
  function [31:0] rv_bne (input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_bne  = enc_b(3'b001, rs1, rs2, off); endfunction
  function [31:0] rv_blt (input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_blt  = enc_b(3'b100, rs1, rs2, off); endfunction
  function [31:0] rv_bge (input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_bge  = enc_b(3'b101, rs1, rs2, off); endfunction
  function [31:0] rv_bltu(input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_bltu = enc_b(3'b110, rs1, rs2, off); endfunction
  function [31:0] rv_bgeu(input [4:0] rs1, input [4:0] rs2, input [31:0] off); rv_bgeu = enc_b(3'b111, rs1, rs2, off); endfunction

  // Jumps / upper immediates
  function [31:0] rv_jal(input [4:0] rd, input [31:0] off);
    rv_jal = {off[20], off[10:1], off[11], off[19:12], rd, OP_JAL};
  endfunction
  function [31:0] rv_jalr (input [4:0] rd, input [31:0] imm, input [4:0] rs1); rv_jalr  = enc_i(OP_JALR, 3'b000, rd, rs1, imm); endfunction
  function [31:0] rv_lui  (input [4:0] rd, input [31:0] imm20); rv_lui   = enc_u(OP_LUI,   rd, imm20); endfunction
  function [31:0] rv_auipc(input [4:0] rd, input [31:0] imm20); rv_auipc = enc_u(OP_AUIPC, rd, imm20); endfunction

  // ---------------------------------------------------------------------------
  // Bookkeeping
  // ---------------------------------------------------------------------------
  reg [31:0]     exp_reg [0:31];
  reg [31:0]     exp_mem [0:DMEM_WORDS-1];
  reg [31:0]     exp_pc;
  reg [31:0]     cur_instr;
  reg [8*8-1:0]  grp_name;
  reg [8*40-1:0] case_name;
  reg            grp_is_instr;       // current group tests an RV32I instruction

  // Per-group results, printed again in the summary
  reg [8*8-1:0]  res_name  [0:63];
  reg            res_instr [0:63];
  reg            res_ok    [0:63];

  integer case_errs;                 // mismatches in the current case
  integer grp_pass, grp_fail;        // cases in the current group
  integer n_grp, n_grp_fail;         // groups (instructions + other checks)
  integer n_instr, n_instr_ok;       // RV32I instructions
  integer n_case, n_case_fail;       // all cases
  integer max_cycles, cyc, k;
  reg     verbose;
  reg     halted;
  reg [31:0] prev_pc;

  // Output goes to both stdout (MCD bit 0) and the log file
  integer        log, log_fd;
  reg [8*256-1:0] log_name;

  // +bench mode
  localparam      N_MNEM = 40;       // mnemonic table size, see mnem_idx
  integer         mix_cnt [0:N_MNEM-1];
  integer         n_cycles, n_instret, n_br_taken, n_br_not_taken;
  integer         stats_fd, exp_reg_idx;
  reg [31:0]      exp_val, cur_pc;
  reg [8*256-1:0] hex_name, stats_name;
  reg [8*32-1:0]  prog_name;
  real            clk_ns;

  // ---------------------------------------------------------------------------
  // Helper tasks
  // ---------------------------------------------------------------------------
  // Architectural register value (x0 always reads 0)
  function [31:0] xreg(input integer r);
    xreg = (r == 0) ? 32'h0 : dut.dp.rf.reg_file_arr[r];
  endfunction

  task tick;
    begin
      #5 clk = 1;
      #5 clk = 0;
    end
  endtask

  task set_pc(input [31:0] addr);
    begin
      dut.dp.pcreg.q = addr;
      #1;
    end
  endtask

  task place(input [31:0] addr, input [31:0] instr);
    imem_u.instr_ram[addr[31:2]] = instr;
  endtask

  task set_reg(input [4:0] r, input [31:0] v);
    if (r != 0) begin
      dut.dp.rf.reg_file_arr[r] = v;
      exp_reg[r] = v;
    end
  endtask

  task set_mem(input [31:0] addr, input [31:0] v);
    begin
      dmem_u.dmem_arr[addr[7:2]] = v;
      exp_mem[addr[7:2]] = v;
    end
  endtask

  task want_reg(input [4:0] r, input [31:0] v);
    if (r != 0) exp_reg[r] = v;
  endtask

  task want_mem(input [31:0] addr, input [31:0] v);
    exp_mem[addr[7:2]] = v;
  endtask

  task want_pc(input [31:0] v);
    exp_pc = v;
  endtask

  // Start a group of cases that together test one instruction
  task grp_begin(input [8*8-1:0] name);
    begin
      grp_name = name;
      grp_pass = 0;
      grp_fail = 0;
      grp_is_instr = 1;
    end
  endtask

  // Start a group that is not an RV32I instruction (reset, x0, program, ...)
  task chk_begin(input [8*8-1:0] name);
    begin
      grp_begin(name);
      grp_is_instr = 0;
    end
  endtask

  task grp_end;
    begin
      res_name[n_grp]  = grp_name;
      res_instr[n_grp] = grp_is_instr;
      res_ok[n_grp]    = (grp_fail == 0);
      n_grp = n_grp + 1;
      if (grp_is_instr) begin
        n_instr = n_instr + 1;
        if (grp_fail == 0) n_instr_ok = n_instr_ok + 1;
      end
      if (grp_fail != 0) n_grp_fail = n_grp_fail + 1;

      if (grp_is_instr)
        $fdisplay(log, "[%s] %s %0d/%0d cases",
                  (grp_fail == 0) ? "WORKING" : "FAILING",
                  ljust(grp_name), grp_pass, grp_pass + grp_fail);
      else
        $fdisplay(log, "[%s] %s %0d/%0d cases  (extra check, not counted)",
                  (grp_fail == 0) ? "PASS   " : "FAIL   ",
                  ljust(grp_name), grp_pass, grp_pass + grp_fail);
    end
  endtask

  // Left-justify an 8-character name, padding with spaces (for aligned columns)
  function [8*8-1:0] ljust(input [8*8-1:0] s);
    integer i;
    begin
      ljust = s;
      for (i = 0; i < 8 && ljust != 0 && ljust[63:56] == 8'h00; i = i + 1)
        ljust = ljust << 8;
      for (i = 0; i < 8; i = i + 1)
        if (ljust[8*i +: 8] == 8'h00) ljust[8*i +: 8] = " ";
    end
  endfunction

  // Print the names of the groups with the given kind / result, 8 per line
  task print_groups(input instr, input ok);
    integer i, n;
    begin
      n = 0;
      for (i = 0; i < n_grp; i = i + 1)
        if (res_instr[i] == instr && res_ok[i] == ok) begin
          if (n % 8 == 0) $fwrite(log, "\n    ");
          $fwrite(log, " %s", ljust(res_name[i]));
          n = n + 1;
        end
      if (n == 0) $fwrite(log, " (none)");
      $fwrite(log, "\n");
    end
  endtask

  // Start a case: fill imem with NOPs, seed every register / dmem word with a
  // known pattern (so stray writes are visible) and point the PC at CASE_PC.
  task tc_begin(input [8*40-1:0] name);
    integer i;
    begin
      case_name = name;
      case_errs = 0;
      cur_instr = NOP;
      reset     = 0;
      clk       = 0;
      for (i = 0; i < IMEM_WORDS; i = i + 1)
        imem_u.instr_ram[i] = NOP;
      dut.dp.rf.reg_file_arr[0] = 32'h0;
      exp_reg[0] = 32'h0;
      for (i = 1; i < 32; i = i + 1) begin
        dut.dp.rf.reg_file_arr[i] = 32'hA5A5_0000 | i;
        exp_reg[i] = 32'hA5A5_0000 | i;
      end
      for (i = 0; i < DMEM_WORDS; i = i + 1) begin
        dmem_u.dmem_arr[i] = 32'h5A00_0000 | (i << 2);
        exp_mem[i] = 32'h5A00_0000 | (i << 2);
      end
      set_pc(CASE_PC);
      exp_pc = CASE_PC + 4;
    end
  endtask

  // Execute one instruction located at addr (one clock cycle)
  task exec_at(input [31:0] addr, input [31:0] instr);
    begin
      cur_instr = instr;
      place(addr, instr);
      set_pc(addr);
      exp_pc = addr + 4;
      tick;
    end
  endtask

  task exec(input [31:0] instr);
    exec_at(CASE_PC, instr);
  endtask

  task report(input integer kind, input integer idx, input [31:0] got, input [31:0] want);
    begin
      if (case_errs == 0)
        $fdisplay(log, "  FAIL %0s: %0s  (instr %h)", grp_name, case_name, cur_instr);
      case (kind)
        0: $fdisplay(log, "         x%0d   = %h, expected %h", idx, got, want);
        1: $fdisplay(log, "         mem[%h] = %h, expected %h", idx << 2, got, want);
        2: $fdisplay(log, "         PC    = %h, expected %h", got, want);
      endcase
      case_errs = case_errs + 1;
    end
  endtask

  // Compare the full architectural state against the expectation
  task tc_end;
    integer i;
    begin
      #1;
      for (i = 1; i < 32; i = i + 1)
        if (dut.dp.rf.reg_file_arr[i] !== exp_reg[i])
          report(0, i, dut.dp.rf.reg_file_arr[i], exp_reg[i]);
      for (i = 0; i < DMEM_WORDS; i = i + 1)
        if (dmem_u.dmem_arr[i] !== exp_mem[i])
          report(1, i, dmem_u.dmem_arr[i], exp_mem[i]);
      if (PC !== exp_pc)
        report(2, 0, PC, exp_pc);

      n_case = n_case + 1;
      if (case_errs == 0) begin
        grp_pass = grp_pass + 1;
        if (verbose) $fdisplay(log, "  pass %0s: %0s", grp_name, case_name);
      end else begin
        grp_fail = grp_fail + 1;
        n_case_fail = n_case_fail + 1;
      end
    end
  endtask

  // ---------------------------------------------------------------------------
  // Case templates (rd = x3, rs1 = x1, rs2 = x2)
  // ---------------------------------------------------------------------------
  // reg-reg / reg-imm ALU op: x1 = a, x2 = b  ->  x3 = res
  task t_alu(input [8*40-1:0] name, input [31:0] instr,
             input [31:0] a, input [31:0] b, input [31:0] res);
    begin
      tc_begin(name);
      set_reg(1, a);
      set_reg(2, b);
      exec(instr);
      want_reg(3, res);
      tc_end;
    end
  endtask

  // load: x1 = base, mem[0x40] = LD_WORD  ->  x3 = res
  task t_load(input [8*40-1:0] name, input [31:0] instr,
              input [31:0] base, input [31:0] res);
    begin
      tc_begin(name);
      set_reg(1, base);
      set_mem(32'h40, LD_WORD);
      exec(instr);
      want_reg(3, res);
      tc_end;
    end
  endtask

  // store: x1 = base, x2 = ST_DATA, mem[0x40] = ST_OLD  ->  mem[0x40] = res
  task t_store(input [8*40-1:0] name, input [31:0] instr,
               input [31:0] base, input [31:0] res);
    begin
      tc_begin(name);
      set_reg(1, base);
      set_reg(2, ST_DATA);
      set_mem(32'h40, ST_OLD);
      exec(instr);
      want_mem(32'h40, res);
      tc_end;
    end
  endtask

  // branch: x1 = a, x2 = b  ->  PC = taken ? CASE_PC + off : CASE_PC + 4
  task t_branch(input [8*40-1:0] name, input [31:0] instr,
                input [31:0] a, input [31:0] b, input taken, input [31:0] off);
    begin
      tc_begin(name);
      set_reg(1, a);
      set_reg(2, b);
      exec(instr);
      if (taken) want_pc(CASE_PC + off);
      tc_end;
    end
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin
    clk         = 0;
    reset       = 0;
    n_grp       = 0;
    n_grp_fail  = 0;
    n_instr     = 0;
    n_instr_ok  = 0;
    n_case      = 0;
    n_case_fail = 0;
    verbose     = $test$plusargs("verbose");
    if (!$value$plusargs("log=%s", log_name)) log_name = "rv32i_results.log";
    log_fd = $fopen(log_name);       // multichannel descriptor, 0 on failure
    log    = log_fd | 1;
    if (log_fd == 0) $display("WARNING: cannot open log file %0s", log_name);
    if (!$value$plusargs("cycles=%d", max_cycles)) max_cycles = 1000;
    if ($test$plusargs("vcd")) begin
      $dumpfile("tb.vcd");
      $dumpvars(0, tb);
    end

    if      ($test$plusargs("bench"))   run_bench;
    else if ($test$plusargs("run_hex")) run_hex_program;
    else                                run_unit_tests;
    if (log_fd != 0) begin
      $display("Log written to %0s", log_name);
      $fclose(log_fd);
    end
    $finish;
  end

  // ---------------------------------------------------------------------------
  // +run_hex: run rv32i_test.hex from reset until the PC stops changing
  // ---------------------------------------------------------------------------
  task run_hex_program;
    begin
      $fdisplay(log, "Running rv32i_test.hex (max %0d cycles)", max_cycles);
      reset = 1;  // async reset: PC = 0 without executing anything
      #1;
      reset = 0;
      #1;
      halted = 0;
      for (cyc = 0; cyc < max_cycles && !halted; cyc = cyc + 1) begin
        prev_pc = PC;
        tick;
        if (PC === prev_pc) halted = 1;
      end
      if (halted) $fdisplay(log, "Halted at PC = %h after %0d cycles", PC, cyc);
      else        $fdisplay(log, "Did NOT halt within %0d cycles, PC = %h", max_cycles, PC);

      $fdisplay(log, "Registers:");
      for (k = 0; k < 32; k = k + 4)
        $fdisplay(log, "  x%2d = %h   x%2d = %h   x%2d = %h   x%2d = %h",
                 k,   xreg(k),   k+1, xreg(k+1),
                 k+2, xreg(k+2), k+3, xreg(k+3));
      $fdisplay(log, "Data memory (initialised words only):");
      for (k = 0; k < DMEM_WORDS; k = k + 1)
        if (^dmem_u.dmem_arr[k] !== 1'bx)
          $fdisplay(log, "  mem[%h] = %h", k << 2, dmem_u.dmem_arr[k]);
    end
  endtask

  // ---------------------------------------------------------------------------
  // +bench: run a benchmark program and measure it
  // ---------------------------------------------------------------------------
  // Mnemonic index of an instruction (0 = not an RV32I instruction)
  function integer mnem_idx(input [31:0] i);
    begin
      mnem_idx = 0;
      case (i[6:0])
        OP_R:
          case (i[14:12])
            3'b000: mnem_idx = i[30] ? 2 : 1;      // SUB : ADD
            3'b001: mnem_idx = 3;                  // SLL
            3'b010: mnem_idx = 4;                  // SLT
            3'b011: mnem_idx = 5;                  // SLTU
            3'b100: mnem_idx = 6;                  // XOR
            3'b101: mnem_idx = i[30] ? 8 : 7;      // SRA : SRL
            3'b110: mnem_idx = 9;                  // OR
            3'b111: mnem_idx = 10;                 // AND
          endcase
        OP_I:
          case (i[14:12])
            3'b000: mnem_idx = 11;                 // ADDI
            3'b010: mnem_idx = 12;                 // SLTI
            3'b011: mnem_idx = 13;                 // SLTIU
            3'b100: mnem_idx = 14;                 // XORI
            3'b110: mnem_idx = 15;                 // ORI
            3'b111: mnem_idx = 16;                 // ANDI
            3'b001: mnem_idx = 17;                 // SLLI
            3'b101: mnem_idx = i[30] ? 19 : 18;    // SRAI : SRLI
          endcase
        OP_LOAD:
          case (i[14:12])
            3'b000: mnem_idx = 20;                 // LB
            3'b001: mnem_idx = 21;                 // LH
            3'b010: mnem_idx = 22;                 // LW
            3'b100: mnem_idx = 23;                 // LBU
            3'b101: mnem_idx = 24;                 // LHU
          endcase
        OP_STORE:
          case (i[14:12])
            3'b000: mnem_idx = 25;                 // SB
            3'b001: mnem_idx = 26;                 // SH
            3'b010: mnem_idx = 27;                 // SW
          endcase
        OP_BR:
          case (i[14:12])
            3'b000: mnem_idx = 28;                 // BEQ
            3'b001: mnem_idx = 29;                 // BNE
            3'b100: mnem_idx = 30;                 // BLT
            3'b101: mnem_idx = 31;                 // BGE
            3'b110: mnem_idx = 32;                 // BLTU
            3'b111: mnem_idx = 33;                 // BGEU
          endcase
        OP_JAL:    mnem_idx = 34;
        OP_JALR:   mnem_idx = 35;
        OP_LUI:    mnem_idx = 36;
        OP_AUIPC:  mnem_idx = 37;
        OP_FENCE:  mnem_idx = 38;
        7'b1110011: mnem_idx = 39;                 // ECALL/EBREAK/CSR
      endcase
    end
  endfunction

  function [8*8-1:0] mnem_name(input integer idx);
    case (idx)
      1: mnem_name = "ADD";    2: mnem_name = "SUB";    3: mnem_name = "SLL";
      4: mnem_name = "SLT";    5: mnem_name = "SLTU";   6: mnem_name = "XOR";
      7: mnem_name = "SRL";    8: mnem_name = "SRA";    9: mnem_name = "OR";
     10: mnem_name = "AND";   11: mnem_name = "ADDI";  12: mnem_name = "SLTI";
     13: mnem_name = "SLTIU"; 14: mnem_name = "XORI";  15: mnem_name = "ORI";
     16: mnem_name = "ANDI";  17: mnem_name = "SLLI";  18: mnem_name = "SRLI";
     19: mnem_name = "SRAI";  20: mnem_name = "LB";    21: mnem_name = "LH";
     22: mnem_name = "LW";    23: mnem_name = "LBU";   24: mnem_name = "LHU";
     25: mnem_name = "SB";    26: mnem_name = "SH";    27: mnem_name = "SW";
     28: mnem_name = "BEQ";   29: mnem_name = "BNE";   30: mnem_name = "BLT";
     31: mnem_name = "BGE";   32: mnem_name = "BLTU";  33: mnem_name = "BGEU";
     34: mnem_name = "JAL";   35: mnem_name = "JALR";  36: mnem_name = "LUI";
     37: mnem_name = "AUIPC"; 38: mnem_name = "FENCE"; 39: mnem_name = "SYSTEM";
      default: mnem_name = "UNKNOWN";
    endcase
  endfunction

  // Instruction class of a mnemonic index
  localparam N_CLASS = 8;
  integer cls_cnt [0:N_CLASS-1];

  function integer mnem_class(input integer idx);
    if      (idx >= 1  && idx <= 10) mnem_class = 1;  // ALU reg-reg
    else if (idx >= 11 && idx <= 19) mnem_class = 2;  // ALU reg-imm
    else if (idx >= 20 && idx <= 24) mnem_class = 3;  // load
    else if (idx >= 25 && idx <= 27) mnem_class = 4;  // store
    else if (idx >= 28 && idx <= 33) mnem_class = 5;  // branch
    else if (idx == 34 || idx == 35) mnem_class = 6;  // jump
    else if (idx == 36 || idx == 37) mnem_class = 7;  // upper immediate
    else                             mnem_class = 0;  // other
  endfunction

  function [8*8-1:0] class_name(input integer c);
    case (c)
      1: class_name = "ALU_R";   2: class_name = "ALU_I";  3: class_name = "LOAD";
      4: class_name = "STORE";   5: class_name = "BRANCH"; 6: class_name = "JUMP";
      7: class_name = "UPPER";   default: class_name = "OTHER";
    endcase
  endfunction

  task run_bench;
    integer i, idx;
    reg     ok;
    begin
      if (!$value$plusargs("hex=%s", hex_name))         hex_name  = "rv32i_test.hex";
      if (!$value$plusargs("name=%s", prog_name))       prog_name = "program";
      if (!$value$plusargs("clk_ns=%f", clk_ns))        clk_ns    = 10.0;
      if (!$value$plusargs("expect_reg=%d", exp_reg_idx)) exp_reg_idx = -1;
      if (!$value$plusargs("expect=%h", exp_val))       exp_reg_idx = -1;
      stats_fd = 0;
      if ($value$plusargs("stats=%s", stats_name)) begin
        stats_fd = $fopen(stats_name, "w");
        if (stats_fd == 0) $fdisplay(log, "WARNING: cannot open stats file %0s", stats_name);
      end

      // imem.v loads rv32i_test.hex at time 0; replace it with the benchmark
      #1;
      for (i = 0; i < IMEM_WORDS; i = i + 1)
        imem_u.instr_ram[i] = 32'h0;
      $readmemh(hex_name, imem_u.instr_ram);

      for (i = 0; i < N_MNEM; i = i + 1)  mix_cnt[i] = 0;
      for (i = 0; i < N_CLASS; i = i + 1) cls_cnt[i] = 0;
      n_cycles       = 0;
      n_instret      = 0;
      n_br_taken     = 0;
      n_br_not_taken = 0;

      reset = 1;  // async reset: PC = 0 without executing anything
      #1;
      reset = 0;
      #1;

      // One instruction per clock: decode what is about to execute, clock it,
      // then look at the new PC to see whether a branch was taken / we halted.
      halted = 0;
      while (n_cycles < max_cycles && !halted) begin
        cur_pc    = PC;
        cur_instr = Instr;
        idx       = mnem_idx(cur_instr);
        tick;
        n_cycles = n_cycles + 1;
        if (^cur_instr !== 1'bx) n_instret = n_instret + 1;
        mix_cnt[idx] = mix_cnt[idx] + 1;
        cls_cnt[mnem_class(idx)] = cls_cnt[mnem_class(idx)] + 1;
        if (mnem_class(idx) == 5) begin
          if (PC !== cur_pc + 4) n_br_taken     = n_br_taken + 1;
          else                   n_br_not_taken = n_br_not_taken + 1;
        end
        if (PC === cur_pc) halted = 1;   // "j ." reached
      end

      ok = (exp_reg_idx < 0) || (xreg(exp_reg_idx) === exp_val);

      $fdisplay(log, "==============================================================");
      $fdisplay(log, " Benchmark %0s  (%0s)", prog_name, hex_name);
      $fdisplay(log, "==============================================================");
      if (halted) $fdisplay(log, " Halted at PC = %h", PC);
      else        $fdisplay(log, " Did NOT halt within %0d cycles, PC = %h", max_cycles, PC);
      $fdisplay(log, " Clock cycles             : %0d", n_cycles);
      $fdisplay(log, " Instructions retired     : %0d  (incl. the final halt jump)", n_instret);
      if (n_instret > 0) begin
        $fdisplay(log, " CPI                      : %0.3f", 1.0 * n_cycles / n_instret);
        $fdisplay(log, " IPC                      : %0.3f", 1.0 * n_instret / n_cycles);
      end
      $fdisplay(log, " Branches taken / not     : %0d / %0d", n_br_taken, n_br_not_taken);
      $fdisplay(log, " At Tclk = %0.3f ns (%0.2f MHz):", clk_ns, 1000.0 / clk_ns);
      $fdisplay(log, "   execution time         : %0.3f us", n_cycles * clk_ns / 1000.0);
      if (n_cycles > 0)
        $fdisplay(log, "   MIPS                   : %0.2f", n_instret * 1000.0 / (n_cycles * clk_ns));
      if (exp_reg_idx >= 0)
        $fdisplay(log, " Result check             : x%0d = %h, expected %h -> %0s",
                  exp_reg_idx, xreg(exp_reg_idx), exp_val, ok ? "PASS" : "FAIL");
      $fdisplay(log, "--------------------------------------------------------------");
      $fdisplay(log, " Instruction mix by class:");
      for (i = 1; i <= N_CLASS; i = i + 1)
        if (cls_cnt[i % N_CLASS] > 0)
          $fdisplay(log, "   %s %8d  %6.2f %%", ljust(class_name(i % N_CLASS)),
                    cls_cnt[i % N_CLASS], 100.0 * cls_cnt[i % N_CLASS] / n_cycles);
      $fdisplay(log, " Instruction mix by mnemonic:");
      for (i = 1; i <= N_MNEM; i = i + 1)
        if (mix_cnt[i % N_MNEM] > 0)
          $fdisplay(log, "   %s %8d  %6.2f %%", ljust(mnem_name(i % N_MNEM)),
                    mix_cnt[i % N_MNEM], 100.0 * mix_cnt[i % N_MNEM] / n_cycles);
      $fdisplay(log, "--------------------------------------------------------------");
      $fdisplay(log, " Registers:");
      for (k = 0; k < 32; k = k + 4)
        $fdisplay(log, "  x%2d = %h   x%2d = %h   x%2d = %h   x%2d = %h",
                 k,   xreg(k),   k+1, xreg(k+1),
                 k+2, xreg(k+2), k+3, xreg(k+3));
      $fdisplay(log, "==============================================================");

      if (stats_fd != 0) begin
        $fdisplay(stats_fd, "program=%0s", prog_name);
        $fdisplay(stats_fd, "hex=%0s", hex_name);
        $fdisplay(stats_fd, "halted=%0d", halted);
        $fdisplay(stats_fd, "cycles=%0d", n_cycles);
        $fdisplay(stats_fd, "instret=%0d", n_instret);
        $fdisplay(stats_fd, "branch_taken=%0d", n_br_taken);
        $fdisplay(stats_fd, "branch_not_taken=%0d", n_br_not_taken);
        if (exp_reg_idx >= 0) begin
          $fdisplay(stats_fd, "check_reg=x%0d", exp_reg_idx);
          $fdisplay(stats_fd, "check_value=%h", xreg(exp_reg_idx));
          $fdisplay(stats_fd, "check_expect=%h", exp_val);
        end
        $fdisplay(stats_fd, "check=%0s", (exp_reg_idx < 0) ? "NONE" : ok ? "PASS" : "FAIL");
        for (i = 0; i < N_CLASS; i = i + 1)
          if (cls_cnt[i] > 0) $fdisplay(stats_fd, "class.%0s=%0d", class_name(i), cls_cnt[i]);
        for (i = 0; i < N_MNEM; i = i + 1)
          if (mix_cnt[i] > 0) $fdisplay(stats_fd, "mix.%0s=%0d", mnem_name(i), mix_cnt[i]);
        $fclose(stats_fd);
      end
    end
  endtask

  // ---------------------------------------------------------------------------
  // Unit tests
  // ---------------------------------------------------------------------------
  task run_unit_tests;
    begin
      $fdisplay(log, "==============================================================");
      $fdisplay(log, " RV32I single-cycle CPU instruction tests");
      $fdisplay(log, "==============================================================");

      // ---------------- Reset ----------------
      chk_begin("RESET");
      tc_begin("async reset forces PC to 0");
      reset = 1;
      #1;
      want_pc(32'h0);
      tc_end;
      tc_begin("PC held at 0 while reset is high");
      reset = 1;
      tick;
      want_pc(32'h0);
      tc_end;
      reset = 0;
      grp_end;

      // ---------------- R-type ----------------
      grp_begin("ADD");
      t_alu("5 + 7",                       rv_add(3,1,2), 5, 7, 12);
      t_alu("10 + -3",                     rv_add(3,1,2), 10, -3, 7);
      t_alu("0xffffffff + 1 wraps to 0",   rv_add(3,1,2), 32'hFFFF_FFFF, 1, 0);
      t_alu("0x7fffffff + 1 (overflow)",   rv_add(3,1,2), 32'h7FFF_FFFF, 1, 32'h8000_0000);
      tc_begin("rd == rs1");
      set_reg(1, 100); set_reg(2, 23);
      exec(rv_add(1,1,2));
      want_reg(1, 123);
      tc_end;
      tc_begin("rd = x0 is not written");
      set_reg(1, 5); set_reg(2, 6);
      exec(rv_add(0,1,2));
      tc_end;
      grp_end;

      grp_begin("SUB");
      t_alu("20 - 7",                      rv_sub(3,1,2), 20, 7, 13);
      t_alu("7 - 20",                      rv_sub(3,1,2), 7, 20, -13);
      t_alu("0 - 1",                       rv_sub(3,1,2), 0, 1, 32'hFFFF_FFFF);
      t_alu("0x80000000 - 1 (overflow)",   rv_sub(3,1,2), 32'h8000_0000, 1, 32'h7FFF_FFFF);
      t_alu("equal operands give 0",       rv_sub(3,1,2), 32'h1234_5678, 32'h1234_5678, 0);
      grp_end;

      grp_begin("SLL");
      t_alu("1 << 4",                      rv_sll(3,1,2), 1, 4, 32'h10);
      t_alu("1 << 31",                     rv_sll(3,1,2), 1, 31, 32'h8000_0000);
      t_alu("shift by 0",                  rv_sll(3,1,2), 32'h1234_5678, 0, 32'h1234_5678);
      t_alu("bit 31 shifted out",          rv_sll(3,1,2), 32'h8000_0001, 1, 32'h2);
      t_alu("only rs2[4:0] used (36->4)",  rv_sll(3,1,2), 32'hF, 36, 32'hF0);
      grp_end;

      grp_begin("SLT");
      t_alu("-1 < 1",                      rv_slt(3,1,2), -1, 1, 1);
      t_alu("1 < -1 is false",             rv_slt(3,1,2), 1, -1, 0);
      t_alu("5 < 5 is false",              rv_slt(3,1,2), 5, 5, 0);
      t_alu("INT_MIN < INT_MAX",           rv_slt(3,1,2), 32'h8000_0000, 32'h7FFF_FFFF, 1);
      t_alu("-2 < -1",                     rv_slt(3,1,2), -2, -1, 1);
      grp_end;

      grp_begin("SLTU");
      t_alu("1 < 0xffffffff",              rv_sltu(3,1,2), 1, 32'hFFFF_FFFF, 1);
      t_alu("0xffffffff < 1 is false",     rv_sltu(3,1,2), 32'hFFFF_FFFF, 1, 0);
      t_alu("5 < 5 is false",              rv_sltu(3,1,2), 5, 5, 0);
      t_alu("0x7fffffff < 0x80000000",     rv_sltu(3,1,2), 32'h7FFF_FFFF, 32'h8000_0000, 1);
      t_alu("snez: x0 < 5",                rv_sltu(3,0,2), 0, 5, 1);
      grp_end;

      grp_begin("XOR");
      t_alu("pattern",                     rv_xor(3,1,2), 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hF0F0_F0F0);
      t_alu("x ^ x = 0",                   rv_xor(3,1,2), 32'h1234_5678, 32'h1234_5678, 0);
      t_alu("x ^ -1 = ~x",                 rv_xor(3,1,2), 32'h1234_5678, 32'hFFFF_FFFF, 32'hEDCB_A987);
      grp_end;

      grp_begin("SRL");
      t_alu("0x80000000 >> 31",            rv_srl(3,1,2), 32'h8000_0000, 31, 1);
      t_alu("0xf0000000 >> 4 (zero fill)", rv_srl(3,1,2), 32'hF000_0000, 4, 32'h0F00_0000);
      t_alu("shift by 0",                  rv_srl(3,1,2), 32'hFFFF_FFFF, 0, 32'hFFFF_FFFF);
      t_alu("only rs2[4:0] used (33->1)",  rv_srl(3,1,2), 32'h8000_0000, 33, 32'h4000_0000);
      grp_end;

      grp_begin("SRA");
      t_alu("0x80000000 >>> 31",           rv_sra(3,1,2), 32'h8000_0000, 31, 32'hFFFF_FFFF);
      t_alu("0xf0000000 >>> 4 (sign fill)",rv_sra(3,1,2), 32'hF000_0000, 4, 32'hFF00_0000);
      t_alu("positive >>> 4",              rv_sra(3,1,2), 32'h7000_0000, 4, 32'h0700_0000);
      t_alu("shift by 0",                  rv_sra(3,1,2), 32'h8765_4321, 0, 32'h8765_4321);
      t_alu("only rs2[4:0] used (36->4)",  rv_sra(3,1,2), 32'h8000_0000, 36, 32'hF800_0000);
      grp_end;

      grp_begin("OR");
      t_alu("pattern",                     rv_or(3,1,2), 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hFFF0_FFF0);
      t_alu("0 | 0",                       rv_or(3,1,2), 0, 0, 0);
      t_alu("msb | lsb",                   rv_or(3,1,2), 32'h8000_0000, 1, 32'h8000_0001);
      grp_end;

      grp_begin("AND");
      t_alu("pattern",                     rv_and(3,1,2), 32'hFF00_FF00, 32'h0FF0_0FF0, 32'h0F00_0F00);
      t_alu("x & -1 = x",                  rv_and(3,1,2), 32'hFFFF_FFFF, 32'h1234_5678, 32'h1234_5678);
      t_alu("disjoint bits give 0",        rv_and(3,1,2), 32'hAAAA_AAAA, 32'h5555_5555, 0);
      grp_end;

      // ---------------- I-type ALU ----------------
      grp_begin("ADDI");
      t_alu("10 + 5",                      rv_addi(3,1,5), 10, 0, 15);
      t_alu("0 + -1",                      rv_addi(3,1,-1), 0, 0, 32'hFFFF_FFFF);
      t_alu("max imm 2047",                rv_addi(3,1,2047), 1, 0, 2048);
      t_alu("min imm -2048",               rv_addi(3,1,-2048), 0, 0, 32'hFFFF_F800);
      t_alu("0x7fffffff + 1 (overflow)",   rv_addi(3,1,1), 32'h7FFF_FFFF, 0, 32'h8000_0000);
      tc_begin("rd == rs1");
      set_reg(1, 41);
      exec(rv_addi(1,1,1));
      want_reg(1, 42);
      tc_end;
      tc_begin("nop (addi x0, x0, 0)");
      exec(NOP);
      tc_end;
      grp_end;

      grp_begin("SLTI");
      t_alu("-5 < 3",                      rv_slti(3,1,3), -5, 0, 1);
      t_alu("5 < -3 is false",             rv_slti(3,1,-3), 5, 0, 0);
      t_alu("7 < 7 is false",              rv_slti(3,1,7), 7, 0, 0);
      t_alu("INT_MIN < -2048",             rv_slti(3,1,-2048), 32'h8000_0000, 0, 1);
      t_alu("0 < -1 is false",             rv_slti(3,1,-1), 0, 0, 0);
      grp_end;

      grp_begin("SLTIU");
      t_alu("1 < 2",                       rv_sltiu(3,1,2), 1, 0, 1);
      t_alu("5 < 1 is false",              rv_sltiu(3,1,1), 5, 0, 0);
      t_alu("imm -1 = 0xffffffff unsigned",rv_sltiu(3,1,-1), 32'hFFFF_FFFE, 0, 1);
      t_alu("seqz: 0 < 1",                 rv_sltiu(3,1,1), 0, 0, 1);
      t_alu("0x80000000 < 0x7ff is false", rv_sltiu(3,1,32'h7FF), 32'h8000_0000, 0, 0);
      grp_end;

      grp_begin("XORI");
      t_alu("pattern",                     rv_xori(3,1,32'h0F0), 32'h00FF_00FF, 0, 32'h00FF_000F);
      t_alu("not: x ^ -1",                 rv_xori(3,1,-1), 32'h1234_5678, 0, 32'hEDCB_A987);
      t_alu("imm sign-extended",           rv_xori(3,1,-2048), 32'h8000_0000, 0, 32'h7FFF_F800);
      grp_end;

      grp_begin("ORI");
      t_alu("pattern",                     rv_ori(3,1,32'h678), 32'h1234_0000, 0, 32'h1234_0678);
      t_alu("imm sign-extended",           rv_ori(3,1,-2048), 1, 0, 32'hFFFF_F801);
      t_alu("0 | 0",                       rv_ori(3,1,0), 0, 0, 0);
      grp_end;

      grp_begin("ANDI");
      t_alu("mask low byte",               rv_andi(3,1,32'hFF), 32'h1234_5678, 0, 32'h78);
      t_alu("imm sign-extended (-16)",     rv_andi(3,1,-16), 32'h1234_5678, 0, 32'h1234_5670);
      t_alu("max positive imm",            rv_andi(3,1,32'h7FF), 32'hFFFF_FFFF, 0, 32'h7FF);
      grp_end;

      grp_begin("SLLI");
      t_alu("1 << 31",                     rv_slli(3,1,31), 1, 0, 32'h8000_0000);
      t_alu("pattern << 4",                rv_slli(3,1,4), 32'h1234_5678, 0, 32'h2345_6780);
      t_alu("shift by 0",                  rv_slli(3,1,0), 32'h1234_5678, 0, 32'h1234_5678);
      grp_end;

      grp_begin("SRLI");
      t_alu("0x80000000 >> 31",            rv_srli(3,1,31), 32'h8000_0000, 0, 1);
      t_alu("pattern >> 4",                rv_srli(3,1,4), 32'h1234_5678, 0, 32'h0123_4567);
      t_alu("zero fill",                   rv_srli(3,1,28), 32'hFFFF_FFFF, 0, 32'hF);
      grp_end;

      grp_begin("SRAI");
      t_alu("0x80000000 >>> 31",           rv_srai(3,1,31), 32'h8000_0000, 0, 32'hFFFF_FFFF);
      t_alu("negative >>> 4 (sign fill)",  rv_srai(3,1,4), 32'h8765_4321, 0, 32'hF876_5432);
      t_alu("positive >>> 30",             rv_srai(3,1,30), 32'h7FFF_FFFF, 0, 1);
      grp_end;

      // ---------------- Loads (mem[0x40] = 80 F1 7F 82) ----------------
      grp_begin("LB");
      t_load("byte 0 (0x82) sign-extended",   rv_lb(3,0,1), 32'h40, 32'hFFFF_FF82);
      t_load("byte 1 (0x7f) positive",        rv_lb(3,1,1), 32'h40, 32'h0000_007F);
      t_load("byte 2 (0xf1)",                 rv_lb(3,2,1), 32'h40, 32'hFFFF_FFF1);
      t_load("byte 3 (0x80)",                 rv_lb(3,3,1), 32'h40, 32'hFFFF_FF80);
      t_load("negative offset -4(0x44)",      rv_lb(3,-4,1), 32'h44, 32'hFFFF_FF82);
      grp_end;

      grp_begin("LH");
      t_load("half 0 (0x7f82) positive",      rv_lh(3,0,1), 32'h40, 32'h0000_7F82);
      t_load("half 1 (0x80f1) sign-extended", rv_lh(3,2,1), 32'h40, 32'hFFFF_80F1);
      t_load("negative offset -2(0x42)",      rv_lh(3,-2,1), 32'h42, 32'h0000_7F82);
      grp_end;

      grp_begin("LW");
      t_load("0(0x40)",                       rv_lw(3,0,1), 32'h40, LD_WORD);
      t_load("positive offset 16(0x30)",      rv_lw(3,16,1), 32'h30, LD_WORD);
      t_load("negative offset -16(0x50)",     rv_lw(3,-16,1), 32'h50, LD_WORD);
      tc_begin("rd == rs1");
      set_reg(1, 32'h40);
      set_mem(32'h40, LD_WORD);
      exec(rv_lw(1,0,1));
      want_reg(1, LD_WORD);
      tc_end;
      grp_end;

      grp_begin("LBU");
      t_load("byte 0 (0x82) zero-extended",   rv_lbu(3,0,1), 32'h40, 32'h82);
      t_load("byte 1 (0x7f)",                 rv_lbu(3,1,1), 32'h40, 32'h7F);
      t_load("byte 2 (0xf1)",                 rv_lbu(3,2,1), 32'h40, 32'hF1);
      t_load("byte 3 (0x80)",                 rv_lbu(3,3,1), 32'h40, 32'h80);
      grp_end;

      grp_begin("LHU");
      t_load("half 0 (0x7f82)",               rv_lhu(3,0,1), 32'h40, 32'h7F82);
      t_load("half 1 (0x80f1) zero-extended", rv_lhu(3,2,1), 32'h40, 32'h80F1);
      t_load("negative offset -2(0x44)",      rv_lhu(3,-2,1), 32'h44, 32'h80F1);
      grp_end;

      // ---------------- Stores (mem[0x40] = 11223344, x2 = AABBCCDD) ----------------
      grp_begin("SB");
      t_store("byte 0",                       rv_sb(2,0,1), 32'h40, 32'h1122_33DD);
      t_store("byte 1",                       rv_sb(2,1,1), 32'h40, 32'h1122_DD44);
      t_store("byte 2",                       rv_sb(2,2,1), 32'h40, 32'h11DD_3344);
      t_store("byte 3",                       rv_sb(2,3,1), 32'h40, 32'hDD22_3344);
      t_store("negative offset -4(0x44)",     rv_sb(2,-4,1), 32'h44, 32'h1122_33DD);
      grp_end;

      grp_begin("SH");
      t_store("half 0",                       rv_sh(2,0,1), 32'h40, 32'h1122_CCDD);
      t_store("half 1",                       rv_sh(2,2,1), 32'h40, 32'hCCDD_3344);
      t_store("negative offset -2(0x44)",     rv_sh(2,-2,1), 32'h44, 32'hCCDD_3344);
      grp_end;

      grp_begin("SW");
      t_store("0(0x40)",                      rv_sw(2,0,1), 32'h40, ST_DATA);
      t_store("offset 4(0x3c), rd field=x4",  rv_sw(2,4,1), 32'h3C, ST_DATA);
      t_store("negative offset -4(0x44)",     rv_sw(2,-4,1), 32'h44, ST_DATA);
      t_store("large offset 0x7f0(-0x7b0)",   rv_sw(2,32'h7F0,1), -32'h7B0, ST_DATA);
      grp_end;

      // ---------------- Branches (at PC 0x100) ----------------
      grp_begin("BEQ");
      t_branch("equal -> taken +16",          rv_beq(1,2,16), 5, 5, 1, 16);
      t_branch("not equal -> not taken",      rv_beq(1,2,16), 5, 6, 0, 16);
      t_branch("equal -> taken backward -32", rv_beq(1,2,-32), -1, -1, 1, -32);
      t_branch("INT_MIN vs 0 -> not taken",   rv_beq(1,2,16), 32'h8000_0000, 0, 0, 16);
      t_branch("offset +0x800 (imm[11])",     rv_beq(1,2,32'h800), 7, 7, 1, 32'h800);
      t_branch("max offset +4094",            rv_beq(1,2,4094), 7, 7, 1, 4094);
      t_branch("min offset -4096",            rv_beq(1,2,-4096), 7, 7, 1, -4096);
      grp_end;

      grp_begin("BNE");
      t_branch("not equal -> taken +16",      rv_bne(1,2,16), 5, 6, 1, 16);
      t_branch("equal -> not taken",          rv_bne(1,2,16), 5, 5, 0, 16);
      t_branch("taken backward -32",          rv_bne(1,2,-32), 1, 32'h8000_0001, 1, -32);
      t_branch("0 vs 0 -> not taken",         rv_bne(1,2,16), 0, 0, 0, 16);
      grp_end;

      grp_begin("BLT");
      t_branch("-1 < 1 -> taken",             rv_blt(1,2,16), -1, 1, 1, 16);
      t_branch("1 < -1 -> not taken",         rv_blt(1,2,16), 1, -1, 0, 16);
      t_branch("5 < 5 -> not taken",          rv_blt(1,2,16), 5, 5, 0, 16);
      t_branch("INT_MIN < INT_MAX -> taken",  rv_blt(1,2,16), 32'h8000_0000, 32'h7FFF_FFFF, 1, 16);
      t_branch("-2 < -1 -> taken backward",   rv_blt(1,2,-32), -2, -1, 1, -32);
      grp_end;

      grp_begin("BGE");
      t_branch("1 >= -1 -> taken",            rv_bge(1,2,16), 1, -1, 1, 16);
      t_branch("-1 >= 1 -> not taken",        rv_bge(1,2,16), -1, 1, 0, 16);
      t_branch("5 >= 5 -> taken",             rv_bge(1,2,16), 5, 5, 1, 16);
      t_branch("INT_MAX >= INT_MIN -> taken", rv_bge(1,2,-32), 32'h7FFF_FFFF, 32'h8000_0000, 1, -32);
      t_branch("-2 >= -1 -> not taken",       rv_bge(1,2,16), -2, -1, 0, 16);
      grp_end;

      grp_begin("BLTU");
      t_branch("1 < 0xffffffff -> taken",     rv_bltu(1,2,16), 1, 32'hFFFF_FFFF, 1, 16);
      t_branch("0xffffffff < 1 -> not taken", rv_bltu(1,2,16), 32'hFFFF_FFFF, 1, 0, 16);
      t_branch("5 < 5 -> not taken",          rv_bltu(1,2,16), 5, 5, 0, 16);
      t_branch("0x7fffffff < 0x80000000",     rv_bltu(1,2,-32), 32'h7FFF_FFFF, 32'h8000_0000, 1, -32);
      grp_end;

      grp_begin("BGEU");
      t_branch("0xffffffff >= 1 -> taken",    rv_bgeu(1,2,16), 32'hFFFF_FFFF, 1, 1, 16);
      t_branch("1 >= 0xffffffff -> not taken",rv_bgeu(1,2,16), 1, 32'hFFFF_FFFF, 0, 16);
      t_branch("5 >= 5 -> taken",             rv_bgeu(1,2,16), 5, 5, 1, 16);
      t_branch("0 >= 0 -> taken backward",    rv_bgeu(1,2,-32), 0, 0, 1, -32);
      grp_end;

      // ---------------- Jumps (at PC 0x100) ----------------
      grp_begin("JAL");
      tc_begin("forward +16, link x1");
      exec(rv_jal(1, 16));
      want_reg(1, CASE_PC + 4); want_pc(CASE_PC + 16);
      tc_end;
      tc_begin("backward -16, link x5");
      exec(rv_jal(5, -16));
      want_reg(5, CASE_PC + 4); want_pc(CASE_PC - 16);
      tc_end;
      tc_begin("j (rd = x0) writes nothing");
      exec(rv_jal(0, 8));
      want_pc(CASE_PC + 8);
      tc_end;
      tc_begin("offset +0x800 (imm[11])");
      exec(rv_jal(1, 32'h800));
      want_reg(1, CASE_PC + 4); want_pc(CASE_PC + 32'h800);
      tc_end;
      tc_begin("offset +0x12340 (imm[19:12])");
      exec(rv_jal(1, 32'h12340));
      want_reg(1, CASE_PC + 4); want_pc(CASE_PC + 32'h12340);
      tc_end;
      grp_end;

      grp_begin("JALR");
      tc_begin("jalr x5, 0(x1)");
      set_reg(1, 32'h200);
      exec(rv_jalr(5, 0, 1));
      want_reg(5, CASE_PC + 4); want_pc(32'h200);
      tc_end;
      tc_begin("negative offset -8(x1)");
      set_reg(1, 32'h200);
      exec(rv_jalr(5, -8, 1));
      want_reg(5, CASE_PC + 4); want_pc(32'h1F8);
      tc_end;
      tc_begin("target bit 0 cleared 3(x1)");
      set_reg(1, 32'h200);
      exec(rv_jalr(5, 3, 1));
      want_reg(5, CASE_PC + 4); want_pc(32'h202);
      tc_end;
      tc_begin("rd == rs1 uses old rs1");
      set_reg(1, 32'h200);
      exec(rv_jalr(1, 4, 1));
      want_reg(1, CASE_PC + 4); want_pc(32'h204);
      tc_end;
      tc_begin("ret (jalr x0, 0(x5))");
      set_reg(5, 32'h40);
      exec(rv_jalr(0, 0, 5));
      want_pc(32'h40);
      tc_end;
      grp_end;

      // ---------------- Upper immediates ----------------
      grp_begin("LUI");
      t_alu("lui 0x12345",                    rv_lui(3, 32'h12345), 0, 0, 32'h1234_5000);
      t_alu("lui 0xfffff",                    rv_lui(3, 32'hFFFFF), 0, 0, 32'hFFFF_F000);
      t_alu("lui 0x80000",                    rv_lui(3, 32'h80000), 0, 0, 32'h8000_0000);
      t_alu("lui 0 clears rd",                rv_lui(3, 0), 0, 0, 0);
      grp_end;

      grp_begin("AUIPC");
      t_alu("auipc 0x12345 @0x100",           rv_auipc(3, 32'h12345), 0, 0, 32'h1234_5100);
      t_alu("auipc 0 @0x100",                 rv_auipc(3, 0), 0, 0, CASE_PC);
      t_alu("auipc 0xfffff @0x100",           rv_auipc(3, 32'hFFFFF), 0, 0, 32'hFFFF_F100);
      tc_begin("auipc 1 @0x1f0");
      exec_at(32'h1F0, rv_auipc(3, 1));
      want_reg(3, 32'h11F0);
      tc_end;
      grp_end;

      // ---------------- Misc ----------------
      chk_begin("FENCE");
      tc_begin("fence iorw,iorw behaves as nop");
      exec(32'h0FF0_000F);
      tc_end;
      grp_end;

      chk_begin("X0");
      tc_begin("write to x0 is ignored");
      place(CASE_PC,     rv_addi(0, 1, 123));
      place(CASE_PC + 4, rv_addi(3, 0, 0));
      cur_instr = rv_addi(0, 1, 123);
      set_pc(CASE_PC);
      tick;
      tick;
      want_reg(3, 0); want_pc(CASE_PC + 8);
      tc_end;
      grp_end;

      // ---------------- Small program: loop + call/return ----------------
      // sum = 1+..+10 with bne loop, sw/lw, jal/jalr call, lui+addi constant
      chk_begin("PROGRAM");
      tc_begin("loop/call/return program");
      place(32'h00, rv_addi(1, 0, 0));        //        addi x1, x0, 0     sum = 0
      place(32'h04, rv_addi(2, 0, 1));        //        addi x2, x0, 1     i = 1
      place(32'h08, rv_addi(3, 0, 11));       //        addi x3, x0, 11
      place(32'h0C, rv_add(1, 1, 2));         // loop:  add  x1, x1, x2
      place(32'h10, rv_addi(2, 2, 1));        //        addi x2, x2, 1
      place(32'h14, rv_bne(2, 3, -8));        //        bne  x2, x3, loop
      place(32'h18, rv_sw(1, 32'h20, 0));     //        sw   x1, 0x20(x0)
      place(32'h1C, rv_jal(5, 12));           //        jal  x5, func
      place(32'h20, rv_lw(7, 32'h20, 0));     //        lw   x7, 0x20(x0)
      place(32'h24, rv_jal(0, 12));           //        j    tail
      place(32'h28, rv_addi(6, 1, 100));      // func:  addi x6, x1, 100
      place(32'h2C, rv_jalr(0, 0, 5));        //        jalr x0, 0(x5)
      place(32'h30, rv_lui(4, 32'hDEADC));    // tail:  lui  x4, 0xdeadc
      place(32'h34, rv_addi(4, 4, -273));     //        addi x4, x4, -273
      place(32'h38, rv_jal(0, 0));            // halt:  j    halt
      cur_instr = rv_addi(1, 0, 0);
      set_pc(32'h0);
      for (cyc = 0; cyc < 200 && PC !== 32'h38; cyc = cyc + 1)
        tick;
      want_reg(1, 55);
      want_reg(2, 11);
      want_reg(3, 11);
      want_reg(4, 32'hDEAD_BEEF);
      want_reg(5, 32'h20);
      want_reg(6, 155);
      want_reg(7, 55);
      want_mem(32'h20, 55);
      want_pc(32'h38);
      tc_end;
      grp_end;

      // ---------------- Summary ----------------
      $fdisplay(log, "==============================================================");
      $fdisplay(log, " SUMMARY");
      $fdisplay(log, "--------------------------------------------------------------");
      $fwrite(log, " Working RV32I instructions (%0d):", n_instr_ok);
      print_groups(1, 1);
      $fwrite(log, " Failing RV32I instructions (%0d):", n_instr - n_instr_ok);
      print_groups(1, 0);
      $fwrite(log, " Other checks passed:");
      print_groups(0, 1);
      $fwrite(log, " Other checks failed:");
      print_groups(0, 0);
      $fdisplay(log, "--------------------------------------------------------------");
      $fdisplay(log, " RV32I instructions working : %0d / %0d", n_instr_ok, n_instr);
      $fdisplay(log, " RV32I instructions failing : %0d / %0d", n_instr - n_instr_ok, n_instr);
      $fdisplay(log, " Test cases passed          : %0d / %0d", n_case - n_case_fail, n_case);
      if (n_grp_fail == 0)
        $fdisplay(log, " ALL TESTS PASSED");
      $fdisplay(log, "==============================================================");
    end
  endtask

endmodule
