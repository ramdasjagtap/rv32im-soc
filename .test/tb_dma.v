// tb_dma.v - unit test for code/dma.v, which copies bytes without the CPU (course 7, lesson 6)
//
//   make test-dma-regs   step 6a: only the registers   (+regs)
//   make test-dma-tx     step 6b: from RAM to a device
//   make test-dma-rx     step 6c: from a device to RAM   (+rx)
//
//   addr 0x00 RAM     address in data memory      0x04 DEV     address of the device's data register
//   addr 0x08 COUNT   bytes still to copy
//   addr 0x0C CTRL    bit 0 START   bit 1 DIR (0 = RAM to device, 1 = device to RAM)
//                     bit 2 KICK    bit 3 IE   bits 5:4 which ready wire to watch
//   addr 0x10 STATUS  bit 0 BUSY    bit 1 DONE (write 1 to clear)
//
// The testbench plays the three neighbours:
//   - the RAM's second port: ram_word comes one clock after ram_addr, as block RAM does
//   - a device: takes (or gives) a byte while its ready wire is 1, then needs 12 clocks
//   - the CPU, which takes the device bus whenever it likes: then gnt = 0
`timescale 1ns/1ps

module tb_dma;
  localparam RAM = 5'h00, DEV = 5'h04, COUNT = 5'h08, CTRL = 5'h0C, STATUS = 5'h10;
  localparam START = 1, DIR = 2, KICK = 4, IE = 8;
  localparam [31:0] DEVICE = 32'h1000_1000;

  reg         clk = 0, reset = 1, sel = 0, we = 0;
  reg  [4:0]  addr = 0;
  reg  [31:0] wdata = 0;
  wire [31:0] rdata, bus_addr, bus_wdata, ram_addr;
  wire        irq, req, bus_we, ram_we;
  wire [7:0]  ram_wdata;
  reg  [31:0] ram_word = 0;
  always #10 clk = ~clk;

  integer cpu = 0;                       // 0 = never uses the bus, 1 = often, 2 = always
  reg     cpu_uses = 0;
  always @(negedge clk) cpu_uses = (cpu == 2) || (cpu == 1 && ($random & 3) != 0);
  wire    gnt = req & ~cpu_uses;

  // the device: ready wire number `line`; the other three wires say the opposite
  reg  [1:0]  line = 1;
  integer     wait_n = 0, n_tx = 0, n_early = 0, n_addr = 0, n_kick = 0, n_rd = 0, spi_mode = 0;
  reg  [7:0]  got [0:255];
  reg  [7:0]  give = 8'h30, dev_byte = 8'h00;
  wire        dev_ready = (wait_n == 0);
  wire [3:0]  ready = dev_ready ? (4'b1 << line) : ~(4'b1 << line);
  wire [31:0] bus_rdata = gnt ? {24'hBAD0BA, dev_byte} : 32'hBAD0_BAD0;

  // the RAM, port B
  reg  [31:0] mem [0:255];
  integer     n_ram_we = 0, n_irq = 0, n_req_idle = 0;
  reg         irq_old = 0;

  dma dut(.clk(clk), .reset(reset), .sel(sel), .we(we), .addr(addr), .wdata(wdata), .rdata(rdata), .irq(irq),
          .ready(ready), .req(req), .gnt(gnt), .bus_addr(bus_addr), .bus_we(bus_we), .bus_wdata(bus_wdata),
          .bus_rdata(bus_rdata), .ram_we(ram_we), .ram_addr(ram_addr), .ram_wdata(ram_wdata), .ram_word(ram_word));

  always @(posedge clk) if (!reset) begin
    ram_word <= mem[ram_addr[9:2]];
    if (ram_we === 1'b1) begin
      mem[ram_addr[9:2]][8 * ram_addr[1:0] +: 8] <= ram_wdata;
      n_ram_we = n_ram_we + 1;
    end
    if (wait_n > 0) wait_n <= wait_n - 1;
    if (gnt === 1'b1) begin
      if (!dev_ready) n_early = n_early + 1;
      if (bus_addr !== DEVICE) n_addr = n_addr + 1;
      if (bus_we === 1'b1 && spi_mode) begin              // SPI: a write starts a transfer
        if (bus_wdata[7:0] === 8'hFF) n_kick = n_kick + 1;
        dev_byte <= give; give <= give + 8'h1D; wait_n <= 12;
      end else if (bus_we === 1'b1) begin                 // UART: a write sends a byte
        got[n_tx % 256] = bus_wdata[7:0]; n_tx = n_tx + 1; wait_n <= 12;
      end else begin
        n_rd = n_rd + 1;
        if (!spi_mode) begin dev_byte <= dev_byte + 8'h1D; wait_n <= 12; end
      end
    end
    if (irq === 1'b1 && !irq_old) n_irq = n_irq + 1;
    irq_old = irq;
  end

  integer pass = 0, fail = 0;
  task check(input cond, input string what);
    begin
      if (cond === 1'b1) begin pass = pass + 1; $display("PASS  %0s", what); end
      else               begin fail = fail + 1; $display("FAIL  %0s", what); end
    end
  endtask
  task store(input s, input [4:0] a, input [31:0] d);
    begin
      @(negedge clk); sel = s; we = 1; addr = a; wdata = d;
      @(negedge clk); sel = 0; we = 0; wdata = 32'hFFFF_FFFF;
    end
  endtask
  reg [31:0] v;
  task load(input [4:0] a);
    begin @(negedge clk); sel = 1; we = 0; addr = a; #1 v = rdata; @(negedge clk); sel = 0; end
  endtask
  task go(input [31:0] ram, input [31:0] n, input [31:0] ctrl);
    begin
      n_tx = 0; n_early = 0; n_addr = 0; n_ram_we = 0; n_irq = 0; n_kick = 0; n_rd = 0;
      store(1, RAM, ram); store(1, DEV, DEVICE); store(1, COUNT, n); store(1, CTRL, ctrl | (line << 4) | START);
    end
  endtask
  integer left;
  task finish;                                            // until DONE, or 40000 clocks
    begin
      left = 4000; v = 0;
      while (left > 0 && !(v[1] === 1'b1)) begin load(STATUS); repeat (8) @(negedge clk); left = left - 1; end
      if (left == 0) $display("      DONE never came (STATUS = %h)", v);
      repeat (30) @(negedge clk);                         // one byte too many would show up now
    end
  endtask

  function [7:0] at(input [31:0] a); at = mem[a[9:2]][8 * a[1:0] +: 8]; endfunction
  integer i, bad;
  task tx_right(input [31:0] ram, input integer n, output ok);
    begin
      bad = 0;
      for (i = 0; i < n; i = i + 1) if (got[i] !== at(ram + i)) bad = bad + 1;
      ok = (bad == 0) && (n_tx == n);
      if (!ok) begin
        $display("      the device got %0d bytes, want %0d", n_tx, n);
        $write("      got "); for (i = 0; i < n_tx && i < 8; i = i + 1) $write(" %h", got[i]);
        $write("   want "); for (i = 0; i < n && i < 8; i = i + 1) $write(" %h", at(ram + i)); $display("");
      end
    end
  endtask
  reg [7:0] first;
  task rx_right(input [31:0] ram, input integer n, output ok);
    begin
      bad = 0;
      for (i = 0; i < n; i = i + 1) if (at(ram + i) !== ((first + 8'h1D * i) & 8'hFF)) bad = bad + 1;
      ok = (bad == 0) && (n_ram_we == n) && at(ram - 1) === 8'hEE && at(ram + n) === 8'hEE;
      if (!ok) begin
        $display("      %0d bytes written into RAM, want %0d; %0d of them wrong", n_ram_we, n, bad);
        $write("      RAM  "); for (i = -1; i <= n && i < 8; i = i + 1) $write(" %h", at(ram + i));
        $write("   want  ee"); for (i = 0; i < n && i < 7; i = i + 1) $write(" %h", 8'(first + 8'h1D * i)); $display("  (ee = not touched)");
      end
    end
  endtask
  task blank; begin for (i = 0; i < 256; i = i + 1) mem[i] = 32'hEEEE_EEEE; end endtask

  reg good;
  initial begin
    for (i = 0; i < 256; i = i + 1) mem[i] = {8'(4*i+3), 8'(4*i+2), 8'(4*i+1), 8'(4*i)} ^ 32'h5A5A_5A5A;
    repeat (3) @(negedge clk); reset = 0;
    if ($test$plusargs("regs")) begin
      // ================= step 6a: the registers =================
      bad = 0;
      for (i = 0; i <= 16; i = i + 4) begin load(i); if (v !== 0) begin bad = bad + 1; $display("      offset %h = %h after reset, want 0", i[7:0], v); end end
      check(bad == 0, "after reset every register reads 0");
      check(irq === 0 && req === 0 && bus_we === 0 && ram_we === 0, "after reset irq, req, bus_we and ram_we are 0");
      store(1, RAM, 32'h0001_0042); load(RAM); check(v === 32'h0001_0042, "RAM reads back");
      store(1, DEV, DEVICE); load(DEV); check(v === DEVICE, "DEV reads back");
      store(1, COUNT, 300); load(COUNT); check(v === 300, "COUNT reads back");
      bad = 0; load(RAM); if (v !== 32'h0001_0042) bad = 1; load(DEV); if (v !== DEVICE) bad = 1;
      check(!bad, "and each store changed only its own register");
      bad = 0;
      for (i = 0; i < 32; i = i + 1) begin
        store(1, CTRL, i << 1); load(CTRL);
        if (v !== (i << 1)) begin bad = bad + 1; if (bad == 1) $display("      wrote CTRL = %b, read %b", 6'(i << 1), v[5:0]); end
      end
      check(bad == 0, "CTRL bits 5:1 read back: RS, IE, KICK, DIR");
      store(1, COUNT, 0); store(1, CTRL, START | IE); load(CTRL);
      check(v === IE, "CTRL bit 0 (START) always reads 0: it is an order, not a setting");
      store(0, RAM, 32'h1234_5678); load(RAM); check(v === 32'h0001_0042, "a store to another device (sel = 0) changes nothing");
      load(STATUS); check(v === 0 && irq === 0, "STATUS stays 0 while nothing has been copied");
      load(5'h14); check(v === 0, "an unused offset reads 0");
    end else if (!$test$plusargs("rx")) begin
      // ================= step 6b: RAM to device =================
      bad = 0; load(STATUS); if (v !== 0) bad = 1; load(COUNT); if (v !== 0) bad = 1;
      check(!bad && irq === 0 && req === 0 && ram_we === 0, "after reset: STATUS 0, COUNT 0, no irq, no req, no ram_we");
      store(1, RAM, 32'h0001_0123); store(1, DEV, DEVICE); store(1, COUNT, 77);
      bad = 0; load(RAM); if (v !== 32'h0001_0123) bad = 1; load(DEV); if (v !== DEVICE) bad = 1; load(COUNT); if (v !== 77) bad = 1;
      check(!bad, "RAM, DEV and COUNT read back");
      repeat (50) @(negedge clk);
      check(n_tx == 0 && req === 0, "without START nothing moves");
      store(0, CTRL, START | (1 << 4)); repeat (50) @(negedge clk);
      check(n_tx == 0, "a store to another device (sel = 0) does not start it");

      go(32'h0001_0042, 10, 0); load(STATUS);
      check(v[1:0] === 2'b01, "while it copies: BUSY = 1, DONE = 0");
      store(1, COUNT, 3); store(1, RAM, 32'h0001_0000);         // must be ignored now
      finish; tx_right(32'h0001_0042, 10, good);
      check(good, "10 bytes from RAM 0x1_0042 arrive at the device, in order (new COUNT and RAM are ignored while busy)");
      check(n_addr == 0, "every byte goes to the address in DEV");
      check(n_early == 0, "it never writes while the device is not ready (CTRL bits 5:4 choose the wire)");
      check(n_ram_we == 0, "it does not write into the RAM");
      load(STATUS); check(v[1:0] === 2'b10, "at the end: BUSY = 0, DONE = 1");
      bad = 0; load(COUNT); if (v !== 0) bad = 1; load(RAM); if (v !== 32'h0001_004C) bad = 1;
      check(!bad, "at the end: COUNT = 0 and RAM = 0x1_004C, the byte after the last one");
      check(irq === 0 && n_irq == 0, "IE = 0: no interrupt");
      store(1, STATUS, 0); load(STATUS); check(v[1] === 1'b1, "writing 0 to STATUS changes nothing");
      store(1, STATUS, 2); load(STATUS); check(v[1] === 1'b0, "writing 2 to STATUS clears DONE");

      line = 2; cpu = 1; go(32'h0001_0081, 40, IE); finish; tx_right(32'h0001_0081, 40, good);
      check(good && n_early == 0, "40 bytes while the CPU often uses the bus: none lost, none twice (move on only when gnt = 1)");
      check(n_irq == 1 && irq === 1'b1, "IE = 1: exactly one interrupt, at the end");
      store(1, STATUS, 2); #1 check(irq === 1'b0, "clearing DONE ends the interrupt");
      cpu = 2; go(32'h0001_0010, 4, 0); repeat (200) @(negedge clk);
      check(n_tx == 0 && req === 1'b1, "the CPU keeps the bus: it asks (req = 1) and waits");
      cpu = 0; finish; tx_right(32'h0001_0010, 4, good); check(good, "and goes on when the bus is free");
      go(32'h0001_0007, 1, 0); load(STATUS); check(v[1] === 1'b0, "a new START clears the old DONE");
      finish; tx_right(32'h0001_0007, 1, good); check(good, "COUNT = 1: exactly one byte");
      store(1, STATUS, 2); go(32'h0001_0007, 0, IE); repeat (200) @(negedge clk); load(STATUS);
      check(n_tx == 0 && v[1:0] === 2'b00, "COUNT = 0: nothing at all, not even DONE");
    end else begin
      // ================= step 6c: device to RAM =================
      line = 2; spi_mode = 1; blank; first = give;
      go(32'h0001_0043, 9, DIR | KICK); finish; rx_right(32'h0001_0043, 9, good);
      check(good, "9 bytes from an SPI-like device land in RAM at 0x1_0043, in order, and nothing else changes");
      check(n_kick == 9, "each byte needs one kick: a write of 0xFF to DEV");
      if (n_kick != 9) $display("      %0d kicks", n_kick);
      check(n_rd == 9, "and one read of DEV");
      check(n_early == 0 && n_addr == 0, "always at the address in DEV, and only while the device is ready");
      bad = 0; load(STATUS); if (v[1:0] !== 2'b10) bad = 1; load(COUNT); if (v !== 0) bad = 1; load(RAM); if (v !== 32'h0001_004C) bad = 1;
      check(!bad, "at the end: DONE = 1, BUSY = 0, COUNT = 0, RAM = 0x1_004C");
      store(1, STATUS, 2);
      cpu = 1; blank; first = give; go(32'h0001_0101, 60, DIR | KICK | IE); finish; rx_right(32'h0001_0101, 60, good);
      check(good && n_early == 0 && n_kick == 60, "60 bytes while the CPU often uses the bus: none lost, none twice");
      check(n_irq == 1, "exactly one interrupt for the whole block");
      cpu = 0; store(1, STATUS, 2);
      blank; first = give; go(32'h0001_0021, 1, DIR | KICK); finish; rx_right(32'h0001_0021, 1, good);
      check(good && n_kick == 1, "COUNT = 1: one kick, one byte");
      store(1, STATUS, 2); blank; go(32'h0001_0021, 0, DIR | KICK); repeat (200) @(negedge clk); load(STATUS);
      check(n_kick == 0 && n_ram_we == 0 && v[1:0] === 2'b00, "COUNT = 0: nothing at all");
      spi_mode = 0; line = 3; wait_n = 0; dev_byte = 8'h51; first = 8'h51; blank;
      go(32'h0001_0035, 5, DIR); finish; rx_right(32'h0001_0035, 5, good);
      check(good && n_tx == 0, "KICK = 0: it only reads, it never writes to the device");
      line = 1; for (i = 0; i < 256; i = i + 1) mem[i] = 32'h0305_070B * (i + 1);
      go(32'h0001_0042, 6, 0); finish; tx_right(32'h0001_0042, 6, good);
      check(good && n_ram_we == 0, "and RAM to device still works");
    end
    $display("");
    if (fail == 0) $display("ALL PASS (%0d checks)", pass);
    else           $display("%0d FAILED, %0d passed", fail, pass);
    $finish;
  end
  initial begin #60_000_000; $display("FAIL  the test did not end (timeout)"); $finish; end
endmodule
