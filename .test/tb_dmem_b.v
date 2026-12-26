// tb_dmem_b.v - unit test for the second port of code/dmem.v (step 6d-1)
//
//   make test-dmem-b
//
//   port A   the CPU: words, halves and bytes, as before
//   port B   DMA: reads a whole word one clock after b_addr, writes one byte
`timescale 1ns/1ps

module tb_dmem_b;
  reg         clk = 0, wr_en = 0, b_we = 0;
  reg  [2:0]  funct3;
  reg  [31:0] addr = 0, wr_data = 0, b_addr = 0;
  reg  [7:0]  b_wdata = 0;
  wire [31:0] rd_data, b_word;
  always #10 clk = ~clk;

  dmem #(.MEM_SIZE(256)) dut(.clk(clk), .wr_en(wr_en), .funct3(funct3), .addr(addr), .wr_data(wr_data), .rd_data(rd_data),
                             .b_we(b_we), .b_addr(b_addr), .b_wdata(b_wdata), .b_word(b_word));

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask
  task a_store(input [2:0] f, input [31:0] a, input [31:0] d);
    begin @(negedge clk); wr_en = 1; funct3 = f; addr = a; wr_data = d; @(negedge clk); wr_en = 0; funct3 = 3'b010; end
  endtask
  task b_store(input [31:0] a, input [7:0] d);
    begin @(negedge clk); b_we = 1; b_addr = a; b_wdata = d; @(negedge clk); b_we = 0; b_wdata = 8'hXX; end
  endtask
  task a_is(input [31:0] a, input [31:0] want, input string what);
    begin @(negedge clk); addr = a; funct3 = 3'b010; @(negedge clk); check(rd_data === want, what);
      if (rd_data !== want) $display("      port A read %h, want %h", rd_data, want); end
  endtask
  task b_is(input [31:0] a, input [31:0] want, input string what);
    begin @(negedge clk); b_addr = a; @(negedge clk); check(b_word === want, what);
      if (b_word !== want) $display("      port B read %h, want %h", b_word, want); end
  endtask

  initial begin
    #1 funct3 = 3'b010; repeat (2) @(negedge clk);
    a_store(3'b010, 32'h0001_0040, 32'h6948_2211);
    a_store(3'b010, 32'h0001_0044, 32'h0000_0021);
    b_is(32'h0001_0040, 32'h6948_2211, "port B reads the word that the CPU stored");
    b_is(32'h0001_0042, 32'h6948_2211, "port B gives the whole word, also for address 0x42");
    @(negedge clk); b_addr = 32'h0001_0044; #1
    check(b_word === 32'h6948_2211, "the new word comes after the clock edge, not at once (that is block RAM)");
    @(negedge clk); check(b_word === 32'h0000_0021, "and then it is there");

    b_store(32'h0001_0040, 8'hA0); a_is(32'h0001_0040, 32'h6948_22A0, "port B writes byte 0 and leaves the other three alone");
    b_store(32'h0001_0041, 8'hA1); a_is(32'h0001_0040, 32'h6948_A1A0, "byte 1");
    b_store(32'h0001_0042, 8'hA2); a_is(32'h0001_0040, 32'h69A2_A1A0, "byte 2");
    b_store(32'h0001_0043, 8'hA3); a_is(32'h0001_0040, 32'hA3A2_A1A0, "byte 3");
    a_is(32'h0001_0044, 32'h0000_0021, "the next word did not change");

    @(negedge clk); b_we = 0; b_addr = 32'h0001_0044; b_wdata = 8'hEE; repeat (3) @(negedge clk);
    a_is(32'h0001_0044, 32'h0000_0021, "b_we = 0: port B writes nothing");

    // both ports in the same clock
    @(negedge clk); wr_en = 1; funct3 = 3'b010; addr = 32'h0001_0080; wr_data = 32'h1234_5678;
                    b_we = 1; b_addr = 32'h0001_0047; b_wdata = 8'h5C;
    @(negedge clk); wr_en = 0; b_we = 0;
    a_is(32'h0001_0080, 32'h1234_5678, "both ports write in the same clock: the CPU's word is there");
    a_is(32'h0001_0044, 32'h5C00_0021, "... and DMA's byte too");
    @(negedge clk); addr = 32'h0001_0080; b_addr = 32'h0001_0040; @(negedge clk);
    check(rd_data === 32'h1234_5678 && b_word === 32'hA3A2_A1A0, "both ports read different words in the same clock");
    a_store(3'b000, 32'h0001_0081, 32'h0000_00EE); a_is(32'h0001_0080, 32'h1234_EE78, "the CPU's sb still works");

    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
endmodule
