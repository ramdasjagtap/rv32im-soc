// tb_decoder.v - unit test for code/addr_decoder.v
//
//   RAM  0x0001_0000 .. 0x0001_3FFF   is_ram = 1   (16 KB)
//   I/O  0x1000_0000 .. 0x1FFF_FFFF   is_io  = 1
//   anything else                     both 0
//
// Part 1 checks hand-picked addresses, mostly the edges of each region.
// Part 2 checks 100000 random addresses against a simple range model,
// and that is_ram and is_io are never 1 at the same time.
//
// Run:
//   make test-decoder
// or
//   iverilog -g2012 -o tb_decoder.vvp .test/tb_decoder.v code/addr_decoder.v
//   vvp tb_decoder.vvp
`timescale 1ns/1ps

module tb_decoder;
  reg  [31:0] addr;
  wire        is_ram, is_io;

  addr_decoder dut(.addr(addr), .is_ram(is_ram), .is_io(is_io));

  integer pass = 0, fail = 0, i;

  task check(input [31:0] a, input exp_ram, input exp_io, input [8*40-1:0] what);
    begin
      addr = a;
      #1;
      if (is_ram === exp_ram && is_io === exp_io) begin
        pass = pass + 1;
        $display("PASS  %h  is_ram=%b is_io=%b   %0s", a, is_ram, is_io, what);
      end else begin
        fail = fail + 1;
        $display("FAIL  %h  is_ram=%b is_io=%b, expected is_ram=%b is_io=%b   %0s",
                 a, is_ram, is_io, exp_ram, exp_io, what);
      end
    end
  endtask

  // the memory map as plain ranges: what the decoder should do
  function model_ram(input [31:0] a);
    model_ram = (a >= 32'h0001_0000) && (a <= 32'h0001_3FFF);
  endfunction
  function model_io(input [31:0] a);
    model_io = (a >= 32'h1000_0000) && (a <= 32'h1FFF_FFFF);
  endfunction

  integer rand_fail = 0;
  reg [31:0] r;

  initial begin
    $display("---- part 1: edges of each region ----");
    check(32'h0000_0000, 0, 0, "ROM, first byte");
    check(32'h0000_0040, 0, 0, "ROM, main of sum10_exit");
    check(32'h0000_3FFC, 0, 0, "ROM, last word");
    check(32'h0000_FFFF, 0, 0, "just below RAM");
    check(32'h0001_0000, 1, 0, "RAM, first byte");
    check(32'h0001_0004, 1, 0, "RAM, second word");
    check(32'h0001_2345, 1, 0, "RAM, somewhere inside");
    check(32'h0001_3FFC, 1, 0, "RAM, last word (top of stack)");
    check(32'h0001_3FFF, 1, 0, "RAM, last byte");
    check(32'h0001_4000, 0, 0, "just above RAM (would alias row 0)");
    check(32'h0001_FFFF, 0, 0, "upper 16 bits 0x0001 but not RAM");
    check(32'h0002_0000, 0, 0, "above RAM");
    check(32'h0011_0000, 0, 0, "RAM + bit 20 (only a full compare catches it)");
    check(32'h8001_0000, 0, 0, "RAM + bit 31");
    check(32'h0FFF_FFFF, 0, 0, "just below I/O");
    check(32'h1000_0000, 0, 1, "CONSOLE");
    check(32'h1000_0004, 0, 1, "EXIT");
    check(32'h1000_0008, 0, 1, "CYCLES");
    check(32'h1001_3000, 0, 1, "inside I/O (a future UART)");
    check(32'h1FFF_FFFF, 0, 1, "I/O, last byte");
    check(32'h2000_0000, 0, 0, "just above I/O");
    check(32'h9000_0000, 0, 0, "bit 31 + 0x1 nibble below it");
    check(32'hFFFF_FFFF, 0, 0, "top of the address space");

    $display("---- part 2: 100000 random addresses ----");
    for (i = 0; i < 100000; i = i + 1) begin
      r = $random;
      // half of them inside or near the two regions, so the edges get hit often
      case (i % 4)
        1: r = 32'h0001_0000 + (r & 32'h0000_7FFF) - 32'h0000_2000;
        2: r = {4'h1, r[27:0]};
        3: r = {r[31:28] ^ 4'h1, r[27:0]};
        default: ;
      endcase
      addr = r;
      #1;
      if (is_ram !== model_ram(r) || is_io !== model_io(r) || (is_ram && is_io)) begin
        rand_fail = rand_fail + 1;
        if (rand_fail <= 10)
          $display("FAIL  %h  is_ram=%b is_io=%b, expected is_ram=%b is_io=%b",
                   r, is_ram, is_io, model_ram(r), model_io(r));
      end
    end
    if (rand_fail == 0) begin
      pass = pass + 1;
      $display("PASS  100000 random addresses match the memory map");
    end else begin
      fail = fail + 1;
      $display("FAIL  %0d of 100000 random addresses", rand_fail);
    end

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
