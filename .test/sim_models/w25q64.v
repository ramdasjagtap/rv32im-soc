// w25q64.v - a simulation model of a Winbond W25Q64 SPI flash, enough for steps 11b/11c.
//
//   module w25q64 (input cs_n, input clk, input di, output dout);
//     cs_n  /CS  (pin 1)    0 = selected
//     clk   CLK  (pin 6)    the master's SCLK, mode 0 or mode 3
//     di    DI   (pin 5)    MOSI: sampled on the RISING edge of CLK
//     dout  DO   (pin 2)    MISO: changes 6 ns after the FALLING edge of CLK; 1 while /CS = 1
//                            (the real pin floats: a pull-up reads 1)
//
// Commands (the first byte after /CS falls; MSB first):
//   9F  JEDEC ID        -> EF 40 17 (Winbond, SPI flash, 64 Mbit), then FF
//   05  read status 1   -> SR1 again and again: bit 0 BUSY, bit 1 WEL
//   06  write enable    WEL = 1        04  write disable   WEL = 0
//   03  read data       A23..A16 A15..A8 A7..A0, then bytes from the address, address + 1, ...
//   02  page program    3 address bytes, then 1..256 data bytes. Bits can only go 1 -> 0
//                       (new = old & data); past the end of the 256-byte page it wraps to
//                       the start of the SAME page.
//   20  sector erase    3 address bytes: the 4 KB sector around the address becomes FF
//   C7 / 60  chip erase everything becomes FF
// 06, 04, 02, 20, C7 run when /CS goes high, and only after a whole number of bytes.
// 02, 20 and C7 need WEL = 1 (else they are ignored), set BUSY for a while, and clear WEL
// when done. While BUSY = 1 every command except 05 is ignored.
//
// Differences from the real chip (to keep the simulation short):
//   - only the low AW address bits are used (default 16: 64 KB, mirrored every 64 KB)
//   - BUSY lasts T_PP = 50 us for a page program and T_SE = 200 us for an erase
//     (the real chip: about 0.4 ms and 45 ms). A program must poll BUSY, never wait a
//     fixed time.
//   - DI must be stable 2 ns before and 3 ns after every rising CLK edge (the real chip:
//     tDVCH 2 ns, tCHDX 5 ns). A change inside that window (the master is in mode 1 or 2,
//     or changes MOSI on the wrong edge) spoils the byte: the command is not understood.
// Counters for the testbench: n_cmd, n_prog, n_erase, n_ignored (02/20/C7 without WEL or
// while busy), n_partial (/CS rose in the middle of a byte), n_timing (DI setup/hold),
// last_prog / last_erase (the full 24-bit address of the last 02 / 20 that ran).
`timescale 1ns/1ps

module w25q64 #(parameter AW = 16, parameter real T_PP = 50_000.0, parameter real T_SE = 200_000.0) (
    input  cs_n,
    input  clk,
    input  di,
    output dout
);
  reg [7:0] mem [0:(1 << AW) - 1];
  integer i;
  initial for (i = 0; i < (1 << AW); i = i + 1) mem[i] = 8'hFF;

  reg        wel = 0, busy = 0;
  reg  [7:0] cmd, in_b, out_b;
  reg        out_on = 0, do_r = 1;
  integer    nbits = 0, nbytes = 0;            // bits of the current byte, bytes since /CS fell
  reg [23:0] addr;
  reg [7:0]  page [0:255];
  integer    npage = 0;
  integer    n_cmd = 0, n_prog = 0, n_erase = 0, n_ignored = 0, n_partial = 0, n_timing = 0;
  reg [23:0] last_prog = 24'hFFFFFF, last_erase = 24'hFFFFFF;   // the 24-bit addresses sent
  realtime   t_di = 0, t_rise = -100;
  reg        spoilt = 0;                 // a DI timing violation in this /CS period

  assign dout = cs_n ? 1'b1 : do_r;

  wire [7:0] sr1 = {6'b0, wel, busy};

  always @(negedge cs_n) begin
    nbits = 0; nbytes = 0; out_on = 0; npage = 0; spoilt = 0;
  end

  always @(di) begin
    t_di = $realtime;
    if (!cs_n && $realtime - t_rise < 3.0) begin n_timing = n_timing + 1; spoil; end
  end
  task spoil;
    begin spoilt = 1; cmd = 8'h00; out_on = 0; end
  endtask

  // a complete byte has arrived on DI
  task got_byte(input [7:0] b);
    begin
      if (spoilt) ;                      // garbage in: the chip does nothing
      else if (nbytes == 0) begin
        cmd = b; n_cmd = n_cmd + 1;
        case (b)
          8'h9F: if (!busy) begin out_b = 8'hEF; out_on = 1; end
          8'h05: begin out_b = sr1; out_on = 1; end
          default: ;
        endcase
      end else begin
        case (cmd)
          8'h9F: if (!busy) out_b = (nbytes == 1) ? 8'h40 : (nbytes == 2) ? 8'h17 : 8'hFF;
          8'h05: out_b = sr1;
          8'h03: if (!busy) begin
                   if (nbytes <= 3) addr = {addr[15:0], b};
                   if (nbytes == 3) begin out_b = mem[addr[AW-1:0]]; out_on = 1; end
                   else if (nbytes > 3) begin addr = addr + 1; out_b = mem[addr[AW-1:0]]; end
                 end
          8'h02, 8'h20: begin
                   if (nbytes <= 3) addr = {addr[15:0], b};
                   else if (cmd == 8'h02) begin page[npage % 256] = b; npage = npage + 1; end
                 end
          default: ;
        endcase
      end
      nbytes = nbytes + 1;
    end
  endtask

  always @(posedge clk) if (!cs_n) begin
    t_rise = $realtime;
    if ($realtime - t_di < 2.0) begin n_timing = n_timing + 1; spoil; end
    in_b = {in_b[6:0], di};
    nbits = nbits + 1;
    if (nbits == 8) begin nbits = 0; got_byte(in_b); end
  end

  // DO: the next bit after every falling edge (in mode 3 the first falling edge comes
  // before any command bit: nothing to send yet)
  always @(negedge clk) if (!cs_n && out_on) begin
    do_r <= #6 out_b[7 - nbits];
  end

  // /CS rises: run the write commands
  integer k;
  always @(posedge cs_n) begin
    if (spoilt) ;
    else if (nbits != 0 && nbytes > 0) n_partial = n_partial + 1;
    else if (nbytes > 0 && !busy) begin
      case (cmd)
        8'h06: wel = 1;
        8'h04: wel = 0;
        8'h02: if (wel && nbytes >= 4 && npage > 0) begin
                 for (k = 0; k < npage && k < 256; k = k + 1)
                   mem[{addr[AW-1:8], 8'h00} | ((addr[7:0] + k) % 256)] =
                     mem[{addr[AW-1:8], 8'h00} | ((addr[7:0] + k) % 256)] & page[k];
                 n_prog = n_prog + 1; last_prog = addr; start_busy(T_PP);
               end else if (nbytes >= 4) n_ignored = n_ignored + 1;
        8'h20: if (wel && nbytes == 4) begin
                 for (k = 0; k < 4096; k = k + 1) mem[{addr[AW-1:12], 12'h000} + k] = 8'hFF;
                 n_erase = n_erase + 1; last_erase = addr; start_busy(T_SE);
               end else n_ignored = n_ignored + 1;
        8'hC7, 8'h60: if (wel && nbytes == 1) begin
                 for (k = 0; k < (1 << AW); k = k + 1) mem[k] = 8'hFF;
                 n_erase = n_erase + 1; start_busy(T_SE);
               end else n_ignored = n_ignored + 1;
        default: ;
      endcase
    end else if (nbytes > 0 && busy && (cmd == 8'h02 || cmd == 8'h20 || cmd == 8'hC7 || cmd == 8'h60))
      n_ignored = n_ignored + 1;
    out_on = 0;
  end

  task start_busy(input real t);
    begin
      busy = 1;
      fork begin #(t); busy = 0; wel = 0; end join_none
    end
  endtask
endmodule
