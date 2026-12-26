// tb_decoder.v - unit test for code/addr_decoder.v
//
//   module addr_decoder (input [31:0] addr, output is_ram, is_uart, is_io, is_imem, is_timer, is_gpio,
//                       is_spi, is_i2c, is_intc, is_pwm, is_adc, is_dma);
//
//   IMEM  0x0000_0000 .. 0x0000_FFFF   is_imem = 1   (64 KB, imem's write port: stores only,
//                                                    used by the bootloader, step 8e)
//   RAM   0x0001_0000 .. 0x0001_FFFF   is_ram  = 1   (64 KB, dmem inside the soc)
//   UART  0x1000_1000 .. 0x1000_1FFF   is_uart = 1   (uart.v inside the soc)
//   TIMER 0x1000_2000 .. 0x1000_2FFF   is_timer = 1  (timer.v inside the soc, step 9d-2)
//   GPIO  0x1000_3000 .. 0x1000_3FFF   is_gpio = 1   (gpio.v inside the soc, step 10a)
//   SPI   0x1000_4000 .. 0x1000_4FFF   is_spi  = 1   (spi.v inside the soc, step 11b)
//   I2C   0x1000_5000 .. 0x1000_5FFF   is_i2c  = 1   (i2c.v inside the soc, step 12c)
//   INTC  0x1000_6000 .. 0x1000_6FFF   is_intc = 1   (intc.v inside the soc, step 13b-2)
//   PWM   0x1000_7000 .. 0x1000_7FFF   is_pwm = 1    (pwm.v inside the soc, step 14a-2)
//   ADC   0x1000_8000 .. 0x1000_8FFF   is_adc = 1    (adc.v inside the soc, step 16a-2)
//   DMA   0x1000_9000 .. 0x1000_9FFF   is_dma = 1    (dma.v inside the soc, step 6d of lesson 6)
//   I/O   0x1000_0000 .. 0x1000_0FFF   is_io   = 1   (the io_* port: CONSOLE, EXIT, CYCLES,
//                                                    LEDS. Since step 10a one 4 KB page, like
//                                                    every other device: a new device can no
//                                                    longer overlap it)
//   anything else                      all 0         (0x1000_A000 and up: free pages)
//
// At most ONE of the twelve may be 1 for any address: each address belongs to
// exactly one device (or to none).
//
// Part 1 checks hand-picked addresses, mostly the edges of each region.
// Part 2 checks 100000 random addresses against a simple range model,
// and that never two outputs are 1 at the same time.
//
// Run:
//   make test-decoder
// or
//   iverilog -g2012 -o tb_decoder.vvp .test/tb_decoder.v code/addr_decoder.v
//   vvp tb_decoder.vvp
`timescale 1ns/1ps

module tb_decoder;
  reg  [31:0] addr;
  wire        is_ram, is_uart, is_io, is_imem, is_timer, is_gpio, is_spi, is_i2c, is_intc, is_pwm, is_adc, is_dma;

  addr_decoder dut(.addr(addr), .is_ram(is_ram), .is_uart(is_uart), .is_io(is_io), .is_imem(is_imem),
                    .is_timer(is_timer), .is_gpio(is_gpio), .is_spi(is_spi), .is_i2c(is_i2c), .is_intc(is_intc), .is_pwm(is_pwm),
                    .is_adc(is_adc), .is_dma(is_dma));

  integer pass = 0, fail = 0, i;

  task check(input [31:0] a, input exp_ram, input exp_uart, input exp_io, input exp_imem,
             input exp_timer, input exp_gpio, input exp_spi, input exp_i2c, input exp_intc, input exp_pwm, input [8*56-1:0] what);
    begin
      addr = a;
      #1;
      if (is_ram === exp_ram && is_uart === exp_uart && is_io === exp_io && is_imem === exp_imem
          && is_timer === exp_timer && is_gpio === exp_gpio && is_spi === exp_spi && is_i2c === exp_i2c && is_intc === exp_intc && is_pwm === exp_pwm
          && is_adc === model_adc(a) && is_dma === model_dma(a)) begin
        pass = pass + 1;
        $display("PASS  %h  ram=%b uart=%b io=%b imem=%b timer=%b gpio=%b spi=%b i2c=%b intc=%b pwm=%b   %0s", a, is_ram, is_uart, is_io,
                 is_imem, is_timer, is_gpio, is_spi, is_i2c, is_intc, is_pwm, what);
      end else begin
        fail = fail + 1;
        $display("FAIL  %h  ram=%b uart=%b io=%b imem=%b timer=%b gpio=%b spi=%b i2c=%b intc=%b pwm=%b, expected ram=%b uart=%b io=%b imem=%b timer=%b gpio=%b spi=%b i2c=%b intc=%b pwm=%b   %0s",
                 a, is_ram, is_uart, is_io, is_imem, is_timer, is_gpio, is_spi, is_i2c, is_intc, is_pwm, exp_ram, exp_uart, exp_io, exp_imem, exp_timer,
                 exp_gpio, exp_spi, exp_i2c, exp_intc, exp_pwm, what);
        if (is_adc !== model_adc(a)) $display("      is_adc = %b, expected %b", is_adc, model_adc(a));
        if (is_dma !== model_dma(a)) $display("      is_dma = %b, expected %b", is_dma, model_dma(a));
        $display("      binary %b_%b_%b_%b_%b_%b_%b_%b", a[31:28], a[27:24], a[23:20], a[19:16],
                 a[15:12], a[11:8], a[7:4], a[3:0]);
      end
    end
  endtask

  // the memory map as plain ranges: what the decoder should do
  function model_imem(input [31:0] a);
    model_imem = (a <= 32'h0000_FFFF);
  endfunction
  function model_ram(input [31:0] a);
    model_ram = (a >= 32'h0001_0000) && (a <= 32'h0001_FFFF);
  endfunction
  function model_uart(input [31:0] a);
    model_uart = (a >= 32'h1000_1000) && (a <= 32'h1000_1FFF);
  endfunction
  function model_timer(input [31:0] a);
    model_timer = (a >= 32'h1000_2000) && (a <= 32'h1000_2FFF);
  endfunction
  function model_gpio(input [31:0] a);
    model_gpio = (a >= 32'h1000_3000) && (a <= 32'h1000_3FFF);
  endfunction
  function model_i2c(input [31:0] a);
    model_i2c = (a >= 32'h1000_5000) && (a <= 32'h1000_5FFF);
  endfunction
  function model_intc(input [31:0] a);
    model_intc = (a >= 32'h1000_6000) && (a <= 32'h1000_6FFF);
  endfunction
  function model_pwm(input [31:0] a);
    model_pwm = (a >= 32'h1000_7000) && (a <= 32'h1000_7FFF);
  endfunction
  function model_adc(input [31:0] a);
    model_adc = (a >= 32'h1000_8000) && (a <= 32'h1000_8FFF);
  endfunction
  function model_dma(input [31:0] a);
    model_dma = (a >= 32'h1000_9000) && (a <= 32'h1000_9FFF);
  endfunction
  function model_spi(input [31:0] a);
    model_spi = (a >= 32'h1000_4000) && (a <= 32'h1000_4FFF);
  endfunction
  function model_io(input [31:0] a);
    model_io = (a >= 32'h1000_0000) && (a <= 32'h1000_0FFF);
  endfunction

  integer rand_fail = 0;
  reg [31:0] r;

  initial begin
    $display("---- part 1: edges of each region ----");
    check(32'h0000_0000, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, first byte (the bootloader)");
    check(32'h0000_0040, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, inside the bootloader");
    check(32'h0000_0100, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, first word of a loaded program");
    check(32'h0000_0104, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, second word of a loaded program");
    check(32'h0000_07FC, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, last word of the old 2 KB");
    check(32'h0000_07FF, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, last byte of the old 2 KB");
    check(32'h0000_0800, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, above the old 2 KB (step 15a-3)");
    check(32'h0000_0900, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, same low bits as 0x100");
    check(32'h0000_3FFC, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, at 16 KB");
    check(32'h8000_0100, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "0x100 + bit 31: not imem");
    check(32'h0000_FFFF, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, "imem, last byte, just below RAM");
    check(32'h0001_0000, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, first byte");
    check(32'h0001_0004, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, second word");
    check(32'h0001_2345, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, somewhere inside");
    check(32'h0001_3FFC, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, last word of the old 16 KB");
    check(32'h0001_3FFF, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, last byte of the old 16 KB");
    check(32'h0001_4000, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, above the old 16 KB (step 15a-3)");
    check(32'h0001_FFFC, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, last word (top of stack)");
    check(32'h0001_FFFF, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM, last byte");
    check(32'h0002_0000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "above RAM");
    check(32'h0011_0000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM + bit 20 (only a full compare catches it)");
    check(32'h8001_0000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "RAM + bit 31");
    check(32'h0FFF_FFFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "just below I/O");
    check(32'h1000_0000, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, "CONSOLE (testbench)");
    check(32'h1000_0004, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, "EXIT (testbench)");
    check(32'h1000_0008, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, "CYCLES (testbench)");
    check(32'h1000_0FFF, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, "last byte before the UART page");
    check(32'h1000_1000, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, "UART TXDATA");
    check(32'h1000_1004, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, "UART STATUS");
    check(32'h1000_1008, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, "UART RXDATA");
    check(32'h1000_1FFF, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, "UART page, last byte");
    check(32'h1000_2000, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, "TIMER mtime low");
    check(32'h1000_2004, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, "TIMER mtime high");
    check(32'h1000_2008, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, "TIMER mtimecmp low");
    check(32'h1000_200C, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, "TIMER mtimecmp high");
    check(32'h1000_2FFF, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, "TIMER page, last byte");
    check(32'h1000_3000, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, "GPIO OUT");
    check(32'h1000_3004, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, "GPIO IN");
    check(32'h1000_3008, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, "GPIO DIR");
    check(32'h1000_3010, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, "GPIO IRQ_PEND (step 10b)");
    check(32'h1000_3FFF, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, "GPIO page, last byte");
    check(32'h1000_4000, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, "SPI DATA (step 11b)");
    check(32'h1000_4004, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, "SPI STATUS");
    check(32'h1000_4008, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, "SPI CTRL");
    check(32'h1000_400C, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, "SPI CS");
    check(32'h1000_4FFF, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, "SPI page, last byte");
    check(32'h1001_4000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "SPI + bit 16: nothing (only a full compare)");
    check(32'h9000_4000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "SPI + bit 31: nothing");
    check(32'h1000_5000, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, "I2C DATA (step 12c)");
    check(32'h1000_5004, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, "I2C STATUS");
    check(32'h1000_5008, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, "I2C CMD");
    check(32'h1000_5FFF, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, "I2C page, last byte");
    check(32'h1001_5000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "I2C + bit 16: nothing (only a full compare)");
    check(32'h9000_5000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "I2C + bit 31: nothing");
    check(32'h1000_6000, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, "INTC PENDING (step 13b)");
    check(32'h1000_6004, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, "INTC ENABLE");
    check(32'h1000_6008, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, "INTC CLAIM");
    check(32'h1000_6FFF, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, "INTC page, last byte");
    check(32'h1001_6000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "INTC + bit 16: nothing (only a full compare)");
    check(32'h9000_6000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "INTC + bit 31: nothing");
    check(32'h1000_7000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, "PWM PERIOD (step 14a)");
    check(32'h1000_7004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, "PWM ENABLE");
    check(32'h1000_701C, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, "PWM DUTY3");
    check(32'h1000_7FFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, "PWM page, last byte");
    check(32'h1001_7000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "PWM + bit 16: nothing (only a full compare)");
    check(32'h9000_7000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "PWM + bit 31: nothing");
    check(32'h1000_8000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "ADC STATUS (step 16a): is_adc");
    check(32'h1000_8028, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "ADC TEMP: is_adc");
    check(32'h1000_8FFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "ADC page, last byte: is_adc");
    check(32'h1001_8000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "ADC + bit 16: nothing (only a full compare)");
    check(32'h1000_9000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "DMA RAM (lesson 6): is_dma");
    check(32'h1000_9010, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "DMA STATUS: is_dma");
    check(32'h1000_9FFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "DMA page, last byte: is_dma");
    check(32'h1001_9000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "DMA + bit 16: nothing (only a full compare)");
    check(32'h1000_A000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "next free page: nothing");
    check(32'h1000_8004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "ADC IRQ_EN: is_adc, NOT io (it would hit EXIT)");
    check(32'h1000_F00C, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "free page, offset C: NOT io (it would hit LEDS)");
    check(32'h1001_3000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "GPIO + bit 16: nothing (only a full compare)");
    check(32'h9000_3000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "GPIO + bit 31: nothing");
    check(32'h1001_2000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "TIMER + bit 16: nothing (only a full compare)");
    check(32'h9000_2000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "TIMER + bit 31: nothing");
    check(32'h1001_1000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "UART + bit 16: nothing (only a full compare)");
    check(32'h1800_1000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "UART + bit 27: nothing (only a full compare)");
    check(32'h1000_0000 + 32'h0001_0004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "EXIT + bit 16: nothing (only a full compare)");
    check(32'h1FFF_FFFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "old I/O region, last byte: nothing now");
    check(32'h2000_0000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "above the device region");
    check(32'h9000_1000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "UART + bit 31: nothing");
    check(32'hFFFF_FFFF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "top of the address space");

    $display("---- part 2: 100000 random addresses ----");
    for (i = 0; i < 100000; i = i + 1) begin
      r = $random;
      // half of them inside or near the two regions, so the edges get hit often
      case (i % 6)
        1: r = 32'h0001_0000 + (r & 32'h0001_FFFF) - 32'h0000_8000;
        2: r = {4'h1, r[27:0]};
        3: r = {r[31:28] ^ 4'h1, r[27:0]};
        4: r = 32'h1000_1000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0);   // the UART page, one bit flipped
        5: r = (r[6] ? (32'h1 << r[4:0]) : 0) ^ (r & 32'h0000_FFFF);        // imem, sometimes one high bit set
        default: if (i % 18 == 0) r = 32'h1000_2000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // timer page
                 else if (i % 18 == 12) r = 32'h1000_4000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // SPI page
                 else if (i % 18 == 6) r = 32'h1000_3000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // GPIO page
                 else if (r[20:19] == 0) r = 32'h1000_5000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // I2C page
                 else if (r[20:19] == 1) r = 32'h1000_6000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // INTC page
                 else if (r[20:19] == 2) r = 32'h1000_7000 ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // PWM page
                 else if (r[16]) r = (r[17] ? 32'h1000_8000 : 32'h1000_9000) ^ (32'h1 << r[4:0]) ^ (r[5] ? r[11:0] : 0); // ADC or DMA page
                 else r = {16'h1000, r[15:0]};                             // the 16 pages at 0x1000_xxxx
      endcase
      addr = r;
      #1;
      if (is_ram !== model_ram(r) || is_uart !== model_uart(r) || is_io !== model_io(r)
          || is_imem !== model_imem(r) || is_timer !== model_timer(r) || is_gpio !== model_gpio(r)
          || is_spi !== model_spi(r) || is_i2c !== model_i2c(r) || is_intc !== model_intc(r) || is_pwm !== model_pwm(r) || is_adc !== model_adc(r) || is_dma !== model_dma(r)
          || (is_ram + is_uart + is_io + is_imem + is_timer + is_gpio + is_spi + is_i2c + is_intc + is_pwm + is_adc + is_dma > 1)) begin
        rand_fail = rand_fail + 1;
        if (rand_fail <= 10)
          $display("FAIL  %h  ram=%b uart=%b io=%b imem=%b timer=%b gpio=%b spi=%b i2c=%b intc=%b pwm=%b, expected ram=%b uart=%b io=%b imem=%b timer=%b gpio=%b spi=%b i2c=%b intc=%b pwm=%b",
                   r, is_ram, is_uart, is_io, is_imem, is_timer, is_gpio, is_spi, is_i2c, is_intc, is_pwm,
                   model_ram(r), model_uart(r), model_io(r), model_imem(r), model_timer(r), model_gpio(r), model_spi(r), model_i2c(r), model_intc(r), model_pwm(r));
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
