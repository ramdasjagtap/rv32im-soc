// regfile.v for the PIPELINED core: identical to code/regfile.v, but it writes on the
// FALLING edge, so decode reads the value write back wrote in the same cycle.
module regfile #(parameter DATA_WIDTH = 32)(
  input clk,
  input wr_en,
  input [4:0] rd_addr1, rd_addr2, wr_addr,
  input [DATA_WIDTH-1:0] wr_data,
  output [DATA_WIDTH-1:0] rd_data1, rd_data2
);

 // array of 32 bit, 32 registers. 
 reg [DATA_WIDTH-1:0] reg_file_arr [0:31];

  // initailize the regfile.
  integer  i;
  initial begin
    for (i = 0; i < 32; i++) begin
      reg_file_arr[i] = 0;
    end
  end

  // write enable = 1, write the data in regfile at wr_addr.
 always @(negedge clk) begin
  if(wr_en) begin
    reg_file_arr[wr_addr] <= wr_data; 
  end
 end

 // read the data from regfille.
 assign rd_data1 = (rd_addr1 != 0) ? reg_file_arr[rd_addr1] : 0;
 assign rd_data2 = (rd_addr2 != 0) ? reg_file_arr[rd_addr2] : 0;

endmodule
