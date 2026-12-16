# Changelog

Milestones of the CPU. Each one is a git tag: `git checkout <tag>` shows the project as it
was then.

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
