# Changelog

Milestones of the CPU. Each one is a git tag: `git checkout <tag>` shows the project as it
was then.

## v17-riscv-tests (2026-12-28)
- more board tests on 2026-12-28, all passed: the SPI with a wire from MOSI to MISO, the DMA from a device to
  memory (timer and SPI), the ADC pins A1 to A5
- `sw/examples/adc_all.c`, `dma_rx.c`, `spi_loop.c`: the programs for these tests
- the official riscv-tests for RV32I, M and machine mode: 67 of 67 pass in simulation (56 before these changes), `make test-riscv`:
  - `csr.v`: `misa`, the ID registers, and registers that say "no memory protection, no debug triggers"
  - an invalid constant shift traps, and so does a jump to an address that is not a multiple of 4
  - `dmem.v` consists of four byte lanes (`dmem_lane.v`): misaligned loads and stores work, without extra clocks
  - `imem.v` can be read by loads, and written by byte and halfword stores; `fence.i` fetches again
- `sw/elf2hex.py` makes one start file for each lane, `data_words.hex.0` to `.3`
- Vivado: timing met with 0.810 ns to spare, 3,095 LUTs, 2,216 flip-flops, 32 block RAMs. On the board `sort`, `matmul`,
  `dma_print`, `buttons` and `fib` work
- not tested on the board yet: the SPI with a real flash chip

## v16-microcontroller (2026-12-28)
- the board test: every block except the SPI has run on the PYNQ-Z2 with one bitstream
  (`fib`, `sort`, `matmul`, `dma_print`, `buttons`, `rgb`, `demo`, `tilt`, `knob`)
- the same Verilog as v15-dma; the documents have the results of the test
- not tested on the board yet: SPI, ADC pins A1 to A5, DMA from a device to memory

## v15-dma (2026-12-26)
- `dma.v` at 0x1000_9000: copies bytes from data memory to a device or back, with a "kick" for
  the SPI; one interrupt per block, source 5
- a second bus master: `soc.v` has an arbiter, the CPU goes first and never waits; `MemRead` comes
  out of `riscv.v`; `dmem.v` has a second port; `uart.v` and `spi.v` say `ready`
- `sw/dma.h`, `sw/examples/dma_print.c`: 43 characters while the CPU is free for more than 99.9 %
- the datasheet, `docs/DATASHEET.md`, with figures (`docs/figures/datasheet_figures.py`) and a comparison
  with an ATmega328P and an STM32F103C8
- tests: `make test-dma-regs`, `test-dma-tx`, `test-dma-rx`, `test-dmem-b`, `test-memread`,
  `test-soc-dma`, `test-dma-print`
- Vivado: timing met with 1.443 ns to spare, 2,880 LUTs, 2,197 flip-flops, 32 block RAMs
- on the board since 2026-12-28: `dma_print` prints the whole line, with the same clock count as `make boot-sim`.
  In the first run letters were missing in the terminal; the cause is not known yet

## v14-adc (2026-12-25)
- `adc.v` at 0x1000_8000: the newest sample of A0..A5 and the chip temperature; source 6
- the XADC primitive in `fpga_top.v` (continuous sequence, read through its DRP port)
- `sw/adc.h`, `sw/examples/knob.c`: a knob dims LD4
- Vivado: timing met with 1.605 ns to spare, 2,722 LUTs, 2,138 flip-flops, 32 block RAMs, 1 XADC
- tests: `make test-adc`, `test-soc-adc`, `test-fpga-adc`, `test-knob`
- on the board since 2026-12-28: `knob` shows 5 to 6 mV with A0 at GND, 3288 to 3291 mV at 3.3 V, chip about 42 C

## v13-bram (2026-12-24)
- `imem.v` and `dmem.v` are block RAM, 64 KB each (before: 2 KB and 16 KB of LUTs). The output register
  of the RAM replaces a pipeline register, so there is no extra stall: still 1.53 clocks per instruction
- 2,691 LUTs instead of about 4,900; `ValidD` makes the bubble in ID
- tests: `make check-bram` (Yosys), more checks in `test-imem-write` and `test-decoder`

## v12-pwm (2026-12-24)
- `pwm.v` at 0x1000_7000: four channels, 32-bit period and duty, new values from the next period on
- channels 0-2 share LD4 with the GPIO, channel 3 is on Pmod JB pin 8
- `sw/pwm.h`, `sw/examples/fade.c`, `tilt.c` (the MPU6050 dims the LED); both work on the board
- tests: `make test-pwm`, `test-soc-pwm`, `test-fade`, `test-tilt`

## v11-intc (2026-12-23)
- `intc.v` at 0x1000_6000: PENDING, ENABLE, CLAIM; the lowest source number goes first
- DONE interrupts for the SPI (source 3) and the I2C (source 4)
- `sw/intc.h`, `sw/examples/imu_irq.c`: reads the MPU6050 by interrupts; works on the board
- tests: `make test-spi-irq`, `test-i2c-irq`, `test-irq-bus`, `test-intc`, `test-irq-intc`, `test-imu-irq`

## v10-i2c (2026-12-23)
- `i2c_master.v` and `i2c.v` at 0x1000_5000: 100 kHz, START / STOP / WRITE / READ commands,
  open drain, on Pmod JB
- `sw/i2c.h`, `sw/examples/mpu.c`, `imu.c`: acceleration, temperature and rotation of an MPU6050;
  both work on the board
- tests: `make test-i2c-master`, `test-i2c`, `test-soc-i2c`, `test-mpu`, `test-imu`

## v9-spi (2026-12-16)
- `spi.v` at 0x1000_4000: master, four modes, 98 kHz to 25 MHz, on Pmod JB
- `sw/spi.h`, `sw/examples/flash.c`, `flash_rw.c`: ID, erase, program and read of a W25Q64 flash
- tests: `make test-spi`, `test-soc-spi`, `test-flash`, `test-flash-rw` with a model of the flash
- simulation only: not tried with a real flash chip yet

## v8-gpio (2026-12-16)
- `gpio.v` at 0x1000_3000, 32 pins: OUT, IN (2-FF synchroniser), DIR, OUT_SET / OUT_CLR /
  OUT_TGL (one store changes some bits, no read-modify-write race)
- GPIO interrupts: IRQ_EN, IRQ_PEND (rising edge, write 1 to clear, an edge wins over a
  clear); `irq_ext = uart_irq | gpio_irq`, the handler asks each device
- hardware debouncer: a sample every 1 ms, 3 samples must agree; per pin, DEBOUNCE register
  at 0x20 (`addr` is 6 bits)
- every device decodes exactly its own 4 KB page; `is_io` is 0x1000_0xxx only
- `fpga_top`: BTN1-3, SW0-1, LD4 and LD5 (RGB) on GPIO bits 0-2, 3-4, 8-13; `sw/gpio.h`
- `sw/examples/rgb.c`, `buttons.c`; `+sw`, `+press`, `+bounce` in the board simulation
- on the board: rgb, buttons (one count per press with DEBOUNCE) and demo work; timing met
  at 50 MHz (+2.8 ns), 4920 LUTs (2444 as RAM), 1645 flip-flops
- tests: `make test-gpio`, `test-soc-gpio`, `test-rgb`, `test-irq-gpio`, `test-buttons`

## v7-interrupts (2026-12-14)
- Zicsr: `csr.v` with the six CSR instructions, mscratch, mcycle, minstret
- traps: ecall, ebreak, illegal instructions, mret, mtvec / mepc / mcause, mstatus MIE/MPIE;
  precise in the pipeline
- `timer.v` at 0x1000_2000 (mtime, mtimecmp): the machine timer interrupt
- the UART receive interrupt on the machine external line (mie.MEIE, mcause 0x8000000B)
- `sw/csr.h`; C handlers with `__attribute__((interrupt("machine")))`; `sw/examples/demo.c`
  (echo, blink and primes at once, `-DTICK_MS=` for the board)
- tests: `make test-csr`, `test-trap`, `test-precise`, `test-timer`, `test-soc-timer`,
  `test-irq`, `test-irq-uart`, `test-demo`

## v6-bootloader (2026-11-06)
- imem gets a write port; `is_imem` (0x0000_0000 .. 0x0000_07FF) in the address decoder
- `boot/boot.c`: a bootloader in C (0x000 .. 0x1FF) that receives a program over the UART
  (sync byte, lengths, code, data, checksum), stores it at 0x200 and jumps to it
- `sw/load.py`, `make fpga-boot`, `make load PROG=...`: one bitstream, programs in seconds
- tests: `make test-imem-write`, `make test-boot`, `make boot-sim`

## v5-fpga (2026-11-06)
- `fpga/fpga_top.v` for the PYNQ-Z2: MMCM 125 -> 50 MHz, synchronised reset held until
  LOCKED, LEDs (heartbeat, running, done, exit code bit 0)
- `fpga/pynq_z2.xdc`, `make fpga PROG=...`: the C program is baked into the bitstream
  (`imem`/`dmem` `INIT_FILE`); timing met at 50 MHz
- first run on the board: fib through a USB-serial adapter
- tests: `make test-fpga-top`, `make fpga-sim`

## v4-uart (2026-11-05)
- `uart_tx.v`, `uart_rx.v` (8N1, 2-FF synchroniser, mid-bit sampling), `uart.v` registers
  at 0x1000_1000 (TXDATA, STATUS, RXDATA), `is_uart` in the decoder
- the C runtime's `put_char`/`get_char` use the UART
- tests: `make test-uart-tx`, `test-uart-rx`, `test-uart`, `test-soc-uart`

## v3-rv32im (2026-11-04)
- M extension: `muldiv.v` (one 33x33 signed multiply), `divider.v` (restoring, one bit per
  cycle, 33 cycles) with a pipeline stall; benchmarked
- tests: `make test-muldiv`, `test-divider`, `test-m`; C programs built for rv32i and rv32im

## v2-soc (2026-11-02)
- `soc.v`: 16 KB `dmem` with byte/halfword access, `addr_decoder.v`, I/O port; C programs
  run on it (`make c`)

## v1-pipeline (2026-11-01)
- five-stage pipeline from the single-cycle CPU: forwarding, load-use stall, branch flush;
  compared bit for bit against `ref/single_cycle`; benchmark on Artix-7, Cyclone IV, sky130
